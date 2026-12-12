#!/usr/bin/env php
<?php
/**
 * scan_php52_compat.php — PHP 5.2.17 -> PHP 8.4 static scanner & optional safe auto-fixer
 *
 * Usage:
 *   scan_php52_compat.php [--check | --fix] [--fix-unquoted-keys] [--no-backup] <file_or_dir...>
 *
 * Uses PHP 8.4's native tokenizer (token_get_all) + `php -l` to accurately detect:
 *   1. Unquoted string array keys:   $arr[key], $_POST[id]   (Fatal Error in PHP 8.0+)
 *   2. Call-time pass-by-reference:  foo(&$a)                (Parse Error in PHP 5.4+)
 *   3. Curly-brace string offsets:   $s{0}                   (Parse Error in PHP 8.0+)
 *   4. PHP 4-style constructors:     class Foo { function Foo() ... }
 *   5. Classes without #[AllowDynamicProperties]
 *   6. function __autoload() / mktime() 7th $is_dst argument / `php -l` parse errors
 *   7. Inventory of legacy calls ALREADY handled transparently by mysql40.so + php52_compat.php
 *      (mysql_*, ereg*, split*, each, create_function, mhash*, mcrypt*, DB::connect)
 */

if (PHP_SAPI !== 'cli') {
    fwrite(STDERR, "CLI only\n");
    exit(1);
}

$mode = 'check';
$fixUnquoted = false;
$includeHtml = false;
$backup = true;
$targets = array();

for ($i = 1; $i < $argc; $i++) {
    $arg = $argv[$i];
    if ($arg === '--check') {
        $mode = 'check';
    } elseif ($arg === '--fix') {
        $mode = 'fix';
    } elseif ($arg === '--fix-unquoted-keys') {
        $fixUnquoted = true;
    } elseif ($arg === '--include-html') {
        $includeHtml = true;
    } elseif ($arg === '--no-backup') {
        $backup = false;
    } elseif ($arg === '-h' || $arg === '--help') {
        echo "Usage: scan_php52_compat.php [--check | --fix] [--fix-unquoted-keys] [--include-html] [--no-backup] <path...>\n";
        exit(0);
    } else {
        $targets[] = $arg;
    }
}

if (empty($targets)) {
    fwrite(STDERR, "Usage: scan_php52_compat.php [--check | --fix] [--fix-unquoted-keys] [--include-html] [--no-backup] <path...>\n");
    exit(2);
}

function collect_php_files(array $paths, bool $includeHtml): array
{
    $files = array();
    foreach ($paths as $p) {
        if (is_file($p)) {
            $files[] = $p;
        } elseif (is_dir($p)) {
            $it = new RecursiveIteratorIterator(new RecursiveDirectoryIterator($p, FilesystemIterator::SKIP_DOTS));
            foreach ($it as $fi) {
                if (!$fi->isFile()) {
                    continue;
                }
                $fname = $fi->getFilename();
                if (preg_match('/\.(php|inc|phtml)$/i', $fname)) {
                    $files[] = $fi->getPathname();
                } elseif ($includeHtml && preg_match('/\.html?$/i', $fname)) {
                    $raw = @file_get_contents($fi->getPathname());
                    if ($raw !== false && strpos($raw, '<?') !== false) {
                        $files[] = $fi->getPathname();
                    }
                }
            }
        } else {
            fwrite(STDERR, "Warning: path not found: $p\n");
        }
    }
    sort($files);
    return $files;
}

function lint_file(string $file): ?string
{
    $cmd = escapeshellarg(PHP_BINARY) . ' -l ' . escapeshellarg($file) . ' 2>&1';
    $out = array();
    $rc = 0;
    exec($cmd, $out, $rc);
    return ($rc !== 0) ? trim(implode(' | ', $out)) : null;
}

function is_likely_constant(string $ident): bool
{
    // Treat ALL_CAPS constants (e.g. MYSQL_ASSOC, DB_FETCHMODE_ASSOC, PHP_EOL) and true/false/null as constants
    $lower = strtolower($ident);
    if ($lower === 'true' || $lower === 'false' || $lower === 'null' || $lower === 'self' || $lower === 'parent' || $lower === 'static') {
        return true;
    }
    if (preg_match('/^[A-Z][A-Z0-9_]+$/', $ident)) {
        return true;
    }
    if (defined($ident)) {
        return true;
    }
    return false;
}

function next_non_ws(array $tokens, int $idx): int
{
    $n = count($tokens);
    for ($i = $idx + 1; $i < $n; $i++) {
        if (is_array($tokens[$i]) && ($tokens[$i][0] === T_WHITESPACE || $tokens[$i][0] === T_COMMENT || $tokens[$i][0] === T_DOC_COMMENT)) {
            continue;
        }
        return $i;
    }
    return -1;
}

function prev_non_ws(array $tokens, int $idx): int
{
    for ($i = $idx - 1; $i >= 0; $i--) {
        if (is_array($tokens[$i]) && ($tokens[$i][0] === T_WHITESPACE || $tokens[$i][0] === T_COMMENT || $tokens[$i][0] === T_DOC_COMMENT)) {
            continue;
        }
        return $i;
    }
    return -1;
}

function scan_tokens(string $code, array &$report, bool $rewriteUnquoted): string
{
    $tokens = @token_get_all($code);
    if (!is_array($tokens)) {
        return $code;
    }

    $n = count($tokens);
    $out = '';
    $inFuncDecl = false;
    $funcDeclParenDepth = 0;
    $inForeach = false;
    $foreachParenDepth = 0;

    for ($i = 0; $i < $n; $i++) {
        $tok = $tokens[$i];
        $text = is_array($tok) ? $tok[1] : $tok;
        $line = is_array($tok) ? $tok[2] : 0;

        // Track function declarations (so `function foo(&$a)` is NOT flagged as call-time pass-by-ref)
        if (is_array($tok) && ($tok[0] === T_FUNCTION || $tok[0] === T_FN)) {
            $inFuncDecl = true;
            $funcDeclParenDepth = 0;
        } elseif ($inFuncDecl) {
            if ($text === '(') {
                $funcDeclParenDepth++;
            } elseif ($text === ')') {
                $funcDeclParenDepth--;
                if ($funcDeclParenDepth <= 0) {
                    $inFuncDecl = false;
                }
            }
        }

        // Track foreach ($arr as &$val)
        if (is_array($tok) && $tok[0] === T_FOREACH) {
            $inForeach = true;
            $foreachParenDepth = 0;
        } elseif ($inForeach) {
            if ($text === '(') {
                $foreachParenDepth++;
            } elseif ($text === ')') {
                $foreachParenDepth--;
                if ($foreachParenDepth <= 0) {
                    $inForeach = false;
                }
            }
        }

        // 1. Detect unquoted array key: $var[bare_word] (not inside double-quoted string)
        if ($text === '[') {
            $p = prev_non_ws($tokens, $i);
            $n1 = next_non_ws($tokens, $i);
            if ($p >= 0 && $n1 >= 0 && is_array($tokens[$n1]) && $tokens[$n1][0] === T_STRING) {
                $n2 = next_non_ws($tokens, $n1);
                $prevTok = $tokens[$p];
                $prevIsIndexable = (
                    (is_array($prevTok) && ($prevTok[0] === T_VARIABLE || $prevTok[0] === T_STRING)) ||
                    (!is_array($prevTok) && ($prevTok === ']' || $prevTok === ')'))
                );
                // Ensure it is NOT inside an interpolated double-quoted string `"$a[key]"`
                $insideQuote = ($p > 0 && $tokens[$p - 1] === '"') || ($i > 0 && is_array($tokens[$i - 1]) && $tokens[$i - 1][0] === T_ENCAPSED_AND_WHITESPACE);
                if ($prevIsIndexable && !$insideQuote && $n2 >= 0 && $tokens[$n2] === ']') {
                    $ident = $tokens[$n1][1];
                    if (!is_likely_constant($ident)) {
                        $kline = $tokens[$n1][2];
                        if ($rewriteUnquoted) {
                            $report['fixes'][] = "L{$kline}: unquoted-array-key [{$ident}] -> ['{$ident}']";
                            $out .= "['" . $ident . "']";
                            $i = $n2;
                            continue;
                        } else {
                            $report['unquoted_keys'][] = "L{$kline}: unquoted array key [{$ident}] (Fatal Error in PHP 8.4; use --fix --fix-unquoted-keys or quote manually)";
                        }
                    }
                }
            }
        }

        // 2. Detect call-time pass-by-reference: func(&$var) or func($x, &$var)
        if (!$inFuncDecl && !$inForeach && ($text === '&' || (is_array($tok) && $tok[0] === T_AMPERSAND_FOLLOWED_BY_VAR_OR_VARARG))) {
            $p = prev_non_ws($tokens, $i);
            $n1 = next_non_ws($tokens, $i);
            if ($p >= 0 && $n1 >= 0 && is_array($tokens[$n1]) && $tokens[$n1][0] === T_VARIABLE) {
                $pText = is_array($tokens[$p]) ? $tokens[$p][1] : $tokens[$p];
                if ($pText === '(' || $pText === ',') {
                    // Check preceding token before '(' is not `array` or `=`
                    $pline = $tokens[$n1][2];
                    $report['manual'][] = "L{$pline}: call-time pass-by-reference (&{$tokens[$n1][1]}) — Parse Error in PHP 8.4 (remove & at call site and put & on function definition)";
                }
            }
        }

        $out .= $text;
    }

    return $out;
}

function process_code(string $code, array &$report, bool $rewriteUnquoted): string
{
    // Inventory functions ALREADY covered by mysql40.so + php52_compat.php
    if (preg_match_all('/\b(mysql_[a-z_]+|ereg[i]?(?:_replace)?|spliti?|sql_regcase|each|create_function|mhash[a-z_]*|mcrypt_[a-z_]+|get_magic_quotes_(?:gpc|runtime)|session_(?:register|unregister|is_registered))\s*\(/i', $code, $m)) {
        foreach ($m[1] as $fn) {
            $k = strtolower($fn);
            $report['covered'][$k] = ($report['covered'][$k] ?? 0) + 1;
        }
    }
    if (preg_match_all('/\bDB::(connect|isError)\s*\(/i', $code, $m)) {
        $report['covered']['DB::connect/isError'] = ($report['covered']['DB::connect/isError'] ?? 0) + count($m[0]);
    }

    // Token-based scan for unquoted array keys & call-time pass-by-reference
    $code = scan_tokens($code, $report, $rewriteUnquoted);

    // Auto-fix curly-brace offsets: $var{expr} -> $var[expr]
    $newCode = preg_replace_callback(
        '/(?<!\$)(\$[a-zA-Z_\x80-\xff][a-zA-Z0-9_\x80-\xff]*(?:->[a-zA-Z_\x80-\xff][a-zA-Z0-9_\x80-\xff]*|\[[^\]]*\])*)\{([^{};"\r\n]+)\}/',
        function ($m) use (&$report) {
            $idx = trim($m[2]);
            $isSuperglobal = (bool)preg_match('/^\$_(?:SERVER|GET|POST|COOKIE|REQUEST|SESSION|ENV|FILES)$/', $m[1]);
            if (preg_match('/^[A-Za-z_][A-Za-z0-9_]*$/', $idx) && ($isSuperglobal || !is_likely_constant($idx))) {
                $idx = "'" . $idx . "'";
            }
            $report['fixes'][] = "curly-offset: {$m[0]} -> {$m[1]}[{$idx}]";
            return $m[1] . '[' . $idx . ']';
        },
        $code
    );
    if ($newCode !== null) {
        $code = $newCode;
    }

    // Auto-fix `=& count(...)` -> `= count(...)` (Fatal in PHP 7+/8+)
    $newCode = preg_replace_callback(
        '/=\s*&\s*(count|sizeof|strlen|intval|strval)\s*\(/i',
        function ($m) use (&$report) {
            $report['fixes'][] = "ref-builtin: {$m[0]} -> = {$m[1]}(";
            return '= ' . $m[1] . '(';
        },
        $code
    );
    if ($newCode !== null) {
        $code = $newCode;
    }

    // Auto-fix 0-argument mktime() -> time() (ArgumentCountError in PHP 8.0+)
    $newCode = preg_replace_callback(
        '/\bmktime\s*\(\s*\)/i',
        function ($m) use (&$report) {
            $report['fixes'][] = "mktime-0arg: {$m[0]} -> time()";
            return 'time()';
        },
        $code
    );
    if ($newCode !== null) {
        $code = $newCode;
    }

    // Auto-fix unquoted define(BARE_CONST, ...) -> define('BARE_CONST', ...)
    $newCode = preg_replace_callback(
        '/\bdefine\s*\(\s*([A-Za-z_][A-Za-z0-9_]*)\s*,/',
        function ($m) use (&$report) {
            $report['fixes'][] = "unquoted-define: define({$m[1]}, ...) -> define('{$m[1]}', ...)";
            return "define('{$m[1]}',";
        },
        $code
    );
    if ($newCode !== null) {
        $code = $newCode;
    }

    // Auto-fix PHP 4 constructors
    if (preg_match_all('/\bclass\s+([a-zA-Z_\x80-\xff][a-zA-Z0-9_\x80-\xff]*)\b/i', $code, $cm)) {
        foreach (array_unique($cm[1]) as $cname) {
            $pattern = '/(\bfunction\s+)' . preg_quote($cname, '/') . '(\s*\()/i';
            if (preg_match($pattern, $code) && !preg_match('/\bfunction\s+__construct\s*\(/i', $code)) {
                $code = preg_replace_callback(
                    $pattern,
                    function ($m) use (&$report, $cname) {
                        $report['fixes'][] = "php4-ctor: function {$cname}() -> function __construct()";
                        return $m[1] . '__construct' . $m[2];
                    },
                    $code,
                    1
                );
            }
        }
    }

    // Add #[AllowDynamicProperties] to classes lacking it
    $code = preg_replace_callback(
        '/(^[ \t]*)((?:abstract\s+|final\s+)?class\s+[a-zA-Z_\x80-\xff][a-zA-Z0-9_\x80-\xff]*\b)/m',
        function ($m) use (&$report, $code) {
            $pos = strpos($code, $m[0]);
            if ($pos !== false) {
                $before = substr($code, max(0, $pos - 80), min(80, $pos));
                if (stripos($before, 'AllowDynamicProperties') !== false) {
                    return $m[0];
                }
            }
            $report['fixes'][] = "dynamic-props: added #[\\AllowDynamicProperties] before {$m[2]}";
            return $m[1] . "#[\\AllowDynamicProperties]\n" . $m[1] . $m[2];
        },
        $code
    );

    if (preg_match('/\bfunction\s+__autoload\s*\(/i', $code)) {
        $report['manual'][] = '__autoload() detected — migrate to spl_autoload_register()';
    }
    $lines = explode("\n", $code);
    foreach ($lines as $idx => $line) {
        if (preg_match('/\b(gm)?mktime\s*\((?:[^,()]+,){6}/i', $line)) {
            $report['manual'][] = 'L' . ($idx + 1) . ': mktime()/gmmktime() 7th $is_dst argument removed in PHP 8.0';
        }
    }

    return $code;
}

$files = collect_php_files($targets, $includeHtml);
$totalFiles = count($files);
$fixedFiles = 0;
$lintErrors = 0;
$unquotedTotal = 0;
$manualTotal = 0;
$coveredTotals = array();

echo "=== scan_php52_compat.php (mode={$mode}, fix_unquoted=" . ($fixUnquoted ? 'yes' : 'no') . ", files={$totalFiles}) ===\n";

foreach ($files as $file) {
    $orig = file_get_contents($file);
    $report = array('covered' => array(), 'fixes' => array(), 'unquoted_keys' => array(), 'manual' => array());
    $updated = process_code($orig, $report, ($mode === 'fix' && $fixUnquoted));

    foreach ($report['covered'] as $k => $cnt) {
        $coveredTotals[$k] = ($coveredTotals[$k] ?? 0) + $cnt;
    }
    $unquotedTotal += count($report['unquoted_keys']);
    $manualTotal += count($report['manual']);

    if ($mode === 'fix' && $updated !== $orig) {
        if ($backup) {
            copy($file, $file . '.php52bak');
        }
        file_put_contents($file, $updated);
        $fixedFiles++;
    }

    $lint = lint_file($file);
    if ($lint !== null) {
        $lintErrors++;
    }

    if (!empty($report['fixes']) || !empty($report['unquoted_keys']) || !empty($report['manual']) || $lint !== null) {
        echo "\n[FILE] $file\n";
        foreach ($report['fixes'] as $fx) {
            echo ($mode === 'fix' ? "  [FIXED] " : "  [AUTO-FIXABLE] ") . "$fx\n";
        }
        foreach ($report['unquoted_keys'] as $uq) {
            echo "  [UNQUOTED-KEY] $uq\n";
        }
        foreach ($report['manual'] as $mn) {
            echo "  [MANUAL] $mn\n";
        }
        if ($lint !== null) {
            echo "  [LINT-ERROR] $lint\n";
        } else {
            echo "  [LINT-OK] PHP 8.4 syntax valid\n";
        }
    }
}

echo "\n=== Summary ===\n";
echo "Scanned files:       {$totalFiles}\n";
if ($mode === 'fix') {
    echo "Modified files:      {$fixedFiles}" . ($backup ? " (backups: *.php52bak)" : "") . "\n";
}
echo "Unquoted array keys: {$unquotedTotal}\n";
echo "Manual review items: {$manualTotal}\n";
echo "PHP 8.4 lint errors: {$lintErrors}\n";
if (!empty($coveredTotals)) {
    arsort($coveredTotals);
    echo "Legacy calls handled automatically by mysql40.so + php52_compat.php:\n";
    foreach ($coveredTotals as $fn => $cnt) {
        echo "  - {$fn}: {$cnt}\n";
    }
}
exit(($lintErrors > 0 || $manualTotal > 0 || $unquotedTotal > 0) ? 1 : 0);

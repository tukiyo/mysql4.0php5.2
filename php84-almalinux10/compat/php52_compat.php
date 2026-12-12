<?php
/**
 * php52_compat.php — Runtime compatibility layer for migrating PHP 5.2.17 apps to PHP 8.4
 *
 * Loaded automatically via auto_prepend_file (/etc/php.d/99-php52-compat.ini).
 * Works alongside the native mysql40.so extension (libmysqlclient.so.12).
 *
 * Provides PHP 5.2 functions removed in PHP 7.x / 8.x:
 *   - ereg / eregi / ereg_replace / eregi_replace / split / spliti / sql_regcase
 *   - each / create_function
 *   - get_magic_quotes_gpc / get_magic_quotes_runtime / set_magic_quotes_runtime
 *   - session_register / session_is_registered / session_unregister
 *   - mhash* (via hash / hash_hmac)
 *   - mcrypt* (via OpenSSL with legacy zero-padding compatibility)
 */

if (defined('PHP52_COMPAT_LOADED')) {
    return;
}
define('PHP52_COMPAT_LOADED', true);

/* =========================================================================
 * 1. POSIX Regex (ext/ereg — removed in PHP 7.0)
 * ========================================================================= */
if (!function_exists('_php52_posix_to_pcre')) {
    function _php52_posix_to_pcre($pattern, $case_insensitive = false)
    {
        $delim = "\x01";
        $escaped = str_replace($delim, '\\' . $delim, (string)$pattern);
        return $delim . $escaped . $delim . ($case_insensitive ? 'i' : '');
    }
}

if (!function_exists('ereg')) {
    function ereg($pattern, $string, &$regs = null)
    {
        $pcre = _php52_posix_to_pcre($pattern, false);
        if (func_num_args() >= 3) {
            $m = array();
            $ok = @preg_match($pcre, (string)$string, $m);
            if ($ok === 1) {
                $regs = array();
                foreach ($m as $k => $v) {
                    $regs[$k] = ($v === '') ? false : $v;
                }
                $len = strlen($m[0]);
                return $len > 0 ? $len : 1;
            }
            return false;
        }
        return @preg_match($pcre, (string)$string) === 1 ? 1 : false;
    }
}

if (!function_exists('eregi')) {
    function eregi($pattern, $string, &$regs = null)
    {
        $pcre = _php52_posix_to_pcre($pattern, true);
        if (func_num_args() >= 3) {
            $m = array();
            $ok = @preg_match($pcre, (string)$string, $m);
            if ($ok === 1) {
                $regs = array();
                foreach ($m as $k => $v) {
                    $regs[$k] = ($v === '') ? false : $v;
                }
                $len = strlen($m[0]);
                return $len > 0 ? $len : 1;
            }
            return false;
        }
        return @preg_match($pcre, (string)$string) === 1 ? 1 : false;
    }
}

if (!function_exists('ereg_replace')) {
    function ereg_replace($pattern, $replacement, $string)
    {
        $pcre = _php52_posix_to_pcre($pattern, false);
        return @preg_replace($pcre, (string)$replacement, (string)$string);
    }
}

if (!function_exists('eregi_replace')) {
    function eregi_replace($pattern, $replacement, $string)
    {
        $pcre = _php52_posix_to_pcre($pattern, true);
        return @preg_replace($pcre, (string)$replacement, (string)$string);
    }
}

if (!function_exists('split')) {
    function split($pattern, $string, $limit = -1)
    {
        $pcre = _php52_posix_to_pcre($pattern, false);
        return @preg_split($pcre, (string)$string, (int)$limit);
    }
}

if (!function_exists('spliti')) {
    function spliti($pattern, $string, $limit = -1)
    {
        $pcre = _php52_posix_to_pcre($pattern, true);
        return @preg_split($pcre, (string)$string, (int)$limit);
    }
}

if (!function_exists('sql_regcase')) {
    function sql_regcase($string)
    {
        $out = '';
        $s = (string)$string;
        $len = strlen($s);
        for ($i = 0; $i < $len; $i++) {
            $ch = $s[$i];
            if (ctype_alpha($ch)) {
                $out .= '[' . strtoupper($ch) . strtolower($ch) . ']';
            } else {
                $out .= $ch;
            }
        }
        return $out;
    }
}

/* =========================================================================
 * 2. Core removed functions (each, create_function, magic_quotes, session_*)
 * ========================================================================= */
if (!function_exists('each')) {
    function each(&$array)
    {
        if (!is_array($array)) {
            trigger_error('each(): Argument #1 ($array) must be of type array', E_USER_WARNING);
            return false;
        }
        $key = key($array);
        if ($key === null) {
            return false;
        }
        $value = current($array);
        next($array);
        return array(
            1       => $value,
            'value' => $value,
            0       => $key,
            'key'   => $key,
        );
    }
}

if (!function_exists('create_function')) {
    function create_function($args, $code)
    {
        static $cache = array();
        $key = md5($args . "\0" . $code);
        if (!isset($cache[$key])) {
            $cache[$key] = eval('return function(' . $args . ') {' . $code . '};');
        }
        return $cache[$key];
    }
}

if (!function_exists('get_magic_quotes_gpc')) {
    function get_magic_quotes_gpc()
    {
        return 0;
    }
}

if (!function_exists('get_magic_quotes_runtime')) {
    function get_magic_quotes_runtime()
    {
        return 0;
    }
}

if (!function_exists('set_magic_quotes_runtime')) {
    function set_magic_quotes_runtime($new_setting)
    {
        return false;
    }
}

if (!function_exists('session_register')) {
    function session_register(...$names)
    {
        if (session_status() !== PHP_SESSION_ACTIVE) {
            @session_start();
        }
        foreach ($names as $name) {
            if (is_array($name)) {
                foreach ($name as $n) {
                    $_SESSION[$n] = isset($GLOBALS[$n]) ? $GLOBALS[$n] : null;
                }
            } else {
                $_SESSION[$name] = isset($GLOBALS[$name]) ? $GLOBALS[$name] : null;
            }
        }
        return true;
    }
}

if (!function_exists('session_is_registered')) {
    function session_is_registered($name)
    {
        return isset($_SESSION) && array_key_exists($name, $_SESSION);
    }
}

if (!function_exists('session_unregister')) {
    function session_unregister($name)
    {
        if (isset($_SESSION) && array_key_exists($name, $_SESSION)) {
            unset($_SESSION[$name]);
            return true;
        }
        return false;
    }
}

/* =========================================================================
 * 3. mhash compatibility (via hash / hash_hmac)
 * ========================================================================= */
if (!defined('MHASH_CRC32'))     define('MHASH_CRC32', 0);
if (!defined('MHASH_MD5'))       define('MHASH_MD5', 1);
if (!defined('MHASH_SHA1'))      define('MHASH_SHA1', 2);
if (!defined('MHASH_HAVAL256'))  define('MHASH_HAVAL256', 3);
if (!defined('MHASH_RIPEMD160')) define('MHASH_RIPEMD160', 5);
if (!defined('MHASH_TIGER'))     define('MHASH_TIGER', 7);
if (!defined('MHASH_GOST'))      define('MHASH_GOST', 8);
if (!defined('MHASH_CRC32B'))    define('MHASH_CRC32B', 9);
if (!defined('MHASH_HAVAL224'))  define('MHASH_HAVAL224', 10);
if (!defined('MHASH_HAVAL192'))  define('MHASH_HAVAL192', 11);
if (!defined('MHASH_HAVAL160'))  define('MHASH_HAVAL160', 12);
if (!defined('MHASH_HAVAL128'))  define('MHASH_HAVAL128', 13);
if (!defined('MHASH_TIGER128'))  define('MHASH_TIGER128', 14);
if (!defined('MHASH_TIGER160'))  define('MHASH_TIGER160', 15);
if (!defined('MHASH_MD4'))       define('MHASH_MD4', 16);
if (!defined('MHASH_SHA256'))    define('MHASH_SHA256', 17);
if (!defined('MHASH_ADLER32'))   define('MHASH_ADLER32', 18);
if (!defined('MHASH_SHA224'))    define('MHASH_SHA224', 19);
if (!defined('MHASH_SHA512'))    define('MHASH_SHA512', 20);
if (!defined('MHASH_SHA384'))    define('MHASH_SHA384', 21);
if (!defined('MHASH_WHIRLPOOL')) define('MHASH_WHIRLPOOL', 22);
if (!defined('MHASH_RIPEMD128')) define('MHASH_RIPEMD128', 23);
if (!defined('MHASH_RIPEMD256')) define('MHASH_RIPEMD256', 24);
if (!defined('MHASH_RIPEMD320')) define('MHASH_RIPEMD320', 25);
if (!defined('MHASH_SNEFRU256')) define('MHASH_SNEFRU256', 27);
if (!defined('MHASH_MD2'))       define('MHASH_MD2', 28);
if (!defined('MHASH_FNV132'))    define('MHASH_FNV132', 29);
if (!defined('MHASH_FNV1A32'))   define('MHASH_FNV1A32', 30);
if (!defined('MHASH_FNV164'))    define('MHASH_FNV164', 31);
if (!defined('MHASH_FNV1A64'))   define('MHASH_FNV1A64', 32);
if (!defined('MHASH_JOAAT'))     define('MHASH_JOAAT', 33);

if (!function_exists('_php52_mhash_algo')) {
    function _php52_mhash_algo($hash)
    {
        static $map = array(
            0  => 'crc32',      1  => 'md5',       2  => 'sha1',
            3  => 'haval256,3', 5  => 'ripemd160', 7  => 'tiger192,3',
            8  => 'gost',       9  => 'crc32b',    10 => 'haval224,3',
            11 => 'haval192,3', 12 => 'haval160,3',13 => 'haval128,3',
            14 => 'tiger128,3', 15 => 'tiger160,3',16 => 'md4',
            17 => 'sha256',     18 => 'adler32',   19 => 'sha224',
            20 => 'sha512',     21 => 'sha384',    22 => 'whirlpool',
            23 => 'ripemd128',  24 => 'ripemd256', 25 => 'ripemd320',
            27 => 'snefru256',  28 => 'md2',       29 => 'fnv132',
            30 => 'fnv1a32',    31 => 'fnv164',    32 => 'fnv1a64',
            33 => 'joaat',
        );
        return isset($map[(int)$hash]) ? $map[(int)$hash] : false;
    }
}

if (!function_exists('mhash')) {
    function mhash($hash, $data, $key = null)
    {
        $algo = _php52_mhash_algo($hash);
        if ($algo === false) {
            return false;
        }
        if ($key !== null) {
            return hash_hmac($algo, (string)$data, (string)$key, true);
        }
        return hash($algo, (string)$data, true);
    }
}

if (!function_exists('mhash_get_block_size')) {
    function mhash_get_block_size($hash)
    {
        $algo = _php52_mhash_algo($hash);
        if ($algo === false) return false;
        return strlen(hash($algo, '', true));
    }
}

if (!function_exists('mhash_get_hash_name')) {
    function mhash_get_hash_name($hash)
    {
        $algo = _php52_mhash_algo($hash);
        return $algo === false ? false : strtoupper($algo);
    }
}

if (!function_exists('mhash_count')) {
    function mhash_count()
    {
        return 33;
    }
}

/* =========================================================================
 * 4. mcrypt compatibility (removed in PHP 7.2 — backed by OpenSSL)
 * ========================================================================= */
if (!defined('MCRYPT_RIJNDAEL_128')) define('MCRYPT_RIJNDAEL_128', 'rijndael-128');
if (!defined('MCRYPT_RIJNDAEL_192')) define('MCRYPT_RIJNDAEL_192', 'rijndael-192');
if (!defined('MCRYPT_RIJNDAEL_256')) define('MCRYPT_RIJNDAEL_256', 'rijndael-256');
if (!defined('MCRYPT_3DES'))         define('MCRYPT_3DES', 'tripledes');
if (!defined('MCRYPT_TRIPLEDES'))    define('MCRYPT_TRIPLEDES', 'tripledes');
if (!defined('MCRYPT_DES'))          define('MCRYPT_DES', 'des');
if (!defined('MCRYPT_BLOWFISH'))     define('MCRYPT_BLOWFISH', 'blowfish');
if (!defined('MCRYPT_CAST_128'))     define('MCRYPT_CAST_128', 'cast-128');
if (!defined('MCRYPT_RC2'))          define('MCRYPT_RC2', 'rc2');
if (!defined('MCRYPT_ARCFOUR'))      define('MCRYPT_ARCFOUR', 'arcfour');
if (!defined('MCRYPT_MODE_ECB'))     define('MCRYPT_MODE_ECB', 'ecb');
if (!defined('MCRYPT_MODE_CBC'))     define('MCRYPT_MODE_CBC', 'cbc');
if (!defined('MCRYPT_MODE_CFB'))     define('MCRYPT_MODE_CFB', 'cfb');
if (!defined('MCRYPT_MODE_OFB'))     define('MCRYPT_MODE_OFB', 'ofb');
if (!defined('MCRYPT_MODE_NOFB'))    define('MCRYPT_MODE_NOFB', 'nofb');
if (!defined('MCRYPT_MODE_STREAM'))  define('MCRYPT_MODE_STREAM', 'stream');
if (!defined('MCRYPT_RAND'))         define('MCRYPT_RAND', 2);
if (!defined('MCRYPT_DEV_RANDOM'))   define('MCRYPT_DEV_RANDOM', 0);
if (!defined('MCRYPT_DEV_URANDOM'))  define('MCRYPT_DEV_URANDOM', 1);

if (!function_exists('_php52_mcrypt_resolve')) {
    function _php52_mcrypt_resolve($cipher, $key, $mode)
    {
        $c = strtolower((string)$cipher);
        $m = strtolower((string)$mode);
        if ($m === 'nofb') $m = 'ofb';
        $klen = strlen((string)$key);

        if ($c === 'rijndael-128') {
            $bits = ($klen <= 16) ? 128 : (($klen <= 24) ? 192 : 256);
            $ksize = (int)($bits / 8);
            $key = str_pad(substr((string)$key, 0, $ksize), $ksize, "\0");
            return array('aes-' . $bits . '-' . $m, $key, 16);
        }
        if ($c === 'tripledes' || $c === '3des') {
            $key = str_pad(substr((string)$key, 0, 24), 24, "\0");
            return array('des-ede3-' . $m, $key, 8);
        }
        if ($c === 'des') {
            $key = str_pad(substr((string)$key, 0, 8), 8, "\0");
            return array('des-' . $m, $key, 8);
        }
        if ($c === 'blowfish') {
            return array('bf-' . $m, (string)$key, 8);
        }
        if ($c === 'cast-128') {
            return array('cast5-' . $m, (string)$key, 8);
        }
        if ($c === 'rc2') {
            return array('rc2-' . $m, (string)$key, 8);
        }
        if ($c === 'arcfour') {
            return array('rc4', (string)$key, 0);
        }
        return array(false, (string)$key, 16);
    }
}

if (!function_exists('mcrypt_get_block_size')) {
    function mcrypt_get_block_size($cipher, $mode = '')
    {
        $c = strtolower((string)$cipher);
        if ($c === 'rijndael-128') return 16;
        if ($c === 'rijndael-192') return 24;
        if ($c === 'rijndael-256') return 32;
        if ($c === 'arcfour') return 1;
        return 8;
    }
}

if (!function_exists('mcrypt_get_iv_size')) {
    function mcrypt_get_iv_size($cipher, $mode)
    {
        $m = strtolower((string)$mode);
        if ($m === 'stream') return 0;
        return mcrypt_get_block_size($cipher, $mode);
    }
}

if (!function_exists('mcrypt_get_key_size')) {
    function mcrypt_get_key_size($cipher, $mode = '')
    {
        $c = strtolower((string)$cipher);
        if ($c === 'rijndael-128' || $c === 'rijndael-192' || $c === 'rijndael-256') return 32;
        if ($c === 'tripledes' || $c === '3des') return 24;
        if ($c === 'des') return 8;
        if ($c === 'blowfish') return 56;
        return 16;
    }
}

if (!function_exists('mcrypt_create_iv')) {
    function mcrypt_create_iv($size, $source = MCRYPT_DEV_URANDOM)
    {
        $size = (int)$size;
        return $size > 0 ? random_bytes($size) : '';
    }
}

if (!function_exists('mcrypt_encrypt')) {
    function mcrypt_encrypt($cipher, $key, $data, $mode, $iv = '')
    {
        list($ossl, $normKey, $block) = _php52_mcrypt_resolve($cipher, $key, $mode);
        if ($ossl === false) {
            trigger_error("mcrypt_encrypt(): Unsupported cipher '$cipher'", E_USER_WARNING);
            return false;
        }
        $data = (string)$data;
        $m = strtolower((string)$mode);
        if ($block > 0 && ($m === 'ecb' || $m === 'cbc')) {
            $rem = strlen($data) % $block;
            if ($rem !== 0) {
                $data .= str_repeat("\0", $block - $rem);
            }
        }
        $useIv = ($m === 'ecb' || $m === 'stream') ? '' : str_pad(substr((string)$iv, 0, $block), $block, "\0");
        return openssl_encrypt($data, $ossl, $normKey, OPENSSL_RAW_DATA | OPENSSL_ZERO_PADDING, $useIv);
    }
}

if (!function_exists('mcrypt_decrypt')) {
    function mcrypt_decrypt($cipher, $key, $data, $mode, $iv = '')
    {
        list($ossl, $normKey, $block) = _php52_mcrypt_resolve($cipher, $key, $mode);
        if ($ossl === false) {
            trigger_error("mcrypt_decrypt(): Unsupported cipher '$cipher'", E_USER_WARNING);
            return false;
        }
        $m = strtolower((string)$mode);
        $useIv = ($m === 'ecb' || $m === 'stream') ? '' : str_pad(substr((string)$iv, 0, $block), $block, "\0");
        return openssl_decrypt((string)$data, $ossl, $normKey, OPENSSL_RAW_DATA | OPENSSL_ZERO_PADDING, $useIv);
    }
}

if (!function_exists('mcrypt_module_open')) {
    function mcrypt_module_open($algorithm, $algorithm_directory, $mode, $mode_directory)
    {
        $td = new stdClass();
        $td->cipher = $algorithm;
        $td->mode   = $mode;
        $td->key    = '';
        $td->iv     = '';
        return $td;
    }
}

if (!function_exists('mcrypt_generic_init')) {
    function mcrypt_generic_init($td, $key, $iv)
    {
        $td->key = (string)$key;
        $td->iv  = (string)$iv;
        return 0;
    }
}

if (!function_exists('mcrypt_generic')) {
    function mcrypt_generic($td, $data)
    {
        return mcrypt_encrypt($td->cipher, $td->key, $data, $td->mode, $td->iv);
    }
}

if (!function_exists('mdecrypt_generic')) {
    function mdecrypt_generic($td, $data)
    {
        return mcrypt_decrypt($td->cipher, $td->key, $data, $td->mode, $td->iv);
    }
}

if (!function_exists('mcrypt_generic_deinit')) {
    function mcrypt_generic_deinit($td)
    {
        $td->key = '';
        $td->iv  = '';
        return true;
    }
}

if (!function_exists('mcrypt_module_close')) {
    function mcrypt_module_close($td)
    {
        return true;
    }
}

<?php
/**
 * PHP 8.4-compatible PEAR::DB (DB-1.7.14 API) backed by native mysql40.so
 *
 * Allows legacy PHP 5.2 applications calling DB::connect("mysql://..."),
 * DB::isError(), $db->query(), $db->getAll(), $db->getRow(), $db->getOne(),
 * $db->prepare()/$db->execute(), $db->autoExecute() to run unmodified on PHP 8.4.
 */

require_once __DIR__ . '/PEAR.php';

if (!defined('DB_OK'))                       define('DB_OK', 1);
if (!defined('DB_ERROR'))                    define('DB_ERROR', -1);
if (!defined('DB_ERROR_SYNTAX'))             define('DB_ERROR_SYNTAX', -2);
if (!defined('DB_ERROR_CONSTRAINT'))         define('DB_ERROR_CONSTRAINT', -3);
if (!defined('DB_ERROR_NOT_FOUND'))          define('DB_ERROR_NOT_FOUND', -4);
if (!defined('DB_ERROR_ALREADY_EXISTS'))     define('DB_ERROR_ALREADY_EXISTS', -5);
if (!defined('DB_ERROR_UNSUPPORTED'))        define('DB_ERROR_UNSUPPORTED', -6);
if (!defined('DB_ERROR_MISMATCH'))           define('DB_ERROR_MISMATCH', -7);
if (!defined('DB_ERROR_INVALID'))            define('DB_ERROR_INVALID', -8);
if (!defined('DB_ERROR_NOT_CAPABLE'))        define('DB_ERROR_NOT_CAPABLE', -9);
if (!defined('DB_ERROR_TRUNCATED'))          define('DB_ERROR_TRUNCATED', -10);
if (!defined('DB_ERROR_INVALID_NUMBER'))     define('DB_ERROR_INVALID_NUMBER', -11);
if (!defined('DB_ERROR_INVALID_DATE'))       define('DB_ERROR_INVALID_DATE', -12);
if (!defined('DB_ERROR_DIVZERO'))            define('DB_ERROR_DIVZERO', -13);
if (!defined('DB_ERROR_NODBSELECTED'))       define('DB_ERROR_NODBSELECTED', -14);
if (!defined('DB_ERROR_CANNOT_CREATE'))      define('DB_ERROR_CANNOT_CREATE', -15);
if (!defined('DB_ERROR_CANNOT_DELETE'))      define('DB_ERROR_CANNOT_DELETE', -16);
if (!defined('DB_ERROR_CANNOT_DROP'))        define('DB_ERROR_CANNOT_DROP', -17);
if (!defined('DB_ERROR_NOSUCHTABLE'))        define('DB_ERROR_NOSUCHTABLE', -18);
if (!defined('DB_ERROR_NOSUCHFIELD'))        define('DB_ERROR_NOSUCHFIELD', -19);
if (!defined('DB_ERROR_NEED_MORE_DATA'))     define('DB_ERROR_NEED_MORE_DATA', -20);
if (!defined('DB_ERROR_NOT_LOCKED'))         define('DB_ERROR_NOT_LOCKED', -21);
if (!defined('DB_ERROR_VALUE_COUNT_ON_ROW')) define('DB_ERROR_VALUE_COUNT_ON_ROW', -22);
if (!defined('DB_ERROR_INVALID_DSN'))        define('DB_ERROR_INVALID_DSN', -23);
if (!defined('DB_ERROR_CONNECT_FAILED'))     define('DB_ERROR_CONNECT_FAILED', -24);
if (!defined('DB_ERROR_EXTENSION_NOT_FOUND'))define('DB_ERROR_EXTENSION_NOT_FOUND', -25);
if (!defined('DB_ERROR_NOSUCHDB'))           define('DB_ERROR_NOSUCHDB', -26);
if (!defined('DB_ERROR_ACCESS_VIOLATION'))   define('DB_ERROR_ACCESS_VIOLATION', -27);

if (!defined('DB_FETCHMODE_DEFAULT'))        define('DB_FETCHMODE_DEFAULT', 0);
if (!defined('DB_FETCHMODE_ORDERED'))        define('DB_FETCHMODE_ORDERED', 1);
if (!defined('DB_FETCHMODE_ASSOC'))          define('DB_FETCHMODE_ASSOC', 2);
if (!defined('DB_FETCHMODE_OBJECT'))         define('DB_FETCHMODE_OBJECT', 3);
if (!defined('DB_FETCHMODE_FLIPPED'))        define('DB_FETCHMODE_FLIPPED', 4);

if (!defined('DB_AUTOQUERY_INSERT'))         define('DB_AUTOQUERY_INSERT', 1);
if (!defined('DB_AUTOQUERY_UPDATE'))         define('DB_AUTOQUERY_UPDATE', 2);

if (!defined('DB_PORTABILITY_NONE'))         define('DB_PORTABILITY_NONE', 0);
if (!defined('DB_PORTABILITY_LOWERCASE'))    define('DB_PORTABILITY_LOWERCASE', 1);
if (!defined('DB_PORTABILITY_RTRIM'))        define('DB_PORTABILITY_RTRIM', 2);
if (!defined('DB_PORTABILITY_ALL'))          define('DB_PORTABILITY_ALL', 63);

#[AllowDynamicProperties]
class DB_Error extends PEAR_Error
{
    public function __construct($code = DB_ERROR, $mode = PEAR_ERROR_RETURN, $level = E_USER_NOTICE, $debuginfo = null)
    {
        if (is_int($code)) {
            parent::__construct('DB Error: ' . DB::errorMessage($code), $code, $mode, $level, $debuginfo);
        } else {
            parent::__construct("DB Error: $code", DB_ERROR, $mode, $level, $debuginfo);
        }
    }
}

#[AllowDynamicProperties]
class DB_row
{
    public function __construct(&$arr)
    {
        foreach ($arr as $key => $value) {
            $this->$key = $value;
        }
    }
}

#[AllowDynamicProperties]
class DB_result
{
    public $dbh;
    public $result;
    public $fetchmode;
    public $row_counter = null;

    public function __construct(&$dbh, $result, $options = array())
    {
        $this->dbh = $dbh;
        $this->result = $result;
        $this->fetchmode = $dbh->fetchmode;
    }

    public function fetchRow($fetchmode = DB_FETCHMODE_DEFAULT, $rownum = null)
    {
        if ($fetchmode === DB_FETCHMODE_DEFAULT) {
            $fetchmode = $this->fetchmode;
        }
        $arr = null;
        $res = $this->dbh->fetchInto($this->result, $arr, $fetchmode, $rownum);
        if ($res === DB_OK) {
            if ($fetchmode === DB_FETCHMODE_OBJECT) {
                return new DB_row($arr);
            }
            return $arr;
        }
        if ($res === null) {
            return null;
        }
        return $res;
    }

    public function fetchInto(&$arr, $fetchmode = DB_FETCHMODE_DEFAULT, $rownum = null)
    {
        if ($fetchmode === DB_FETCHMODE_DEFAULT) {
            $fetchmode = $this->fetchmode;
        }
        $res = $this->dbh->fetchInto($this->result, $arr, $fetchmode, $rownum);
        if ($res === DB_OK && $fetchmode === DB_FETCHMODE_OBJECT) {
            $arr = new DB_row($arr);
        }
        return $res;
    }

    public function numCols()
    {
        return $this->dbh->numCols($this->result);
    }

    public function numRows()
    {
        return $this->dbh->numRows($this->result);
    }

    public function free()
    {
        return $this->dbh->freeResult($this->result);
    }
}

#[AllowDynamicProperties]
class DB
{
    public static function apiVersion()
    {
        return '1.7.14-php84compat';
    }

    public static function isError($value)
    {
        return ($value instanceof PEAR_Error);
    }

    public static function isConnection($value)
    {
        return ($value instanceof DB_common);
    }

    public static function errorMessage($value)
    {
        static $messages = array(
            DB_ERROR                    => 'unknown error',
            DB_ERROR_ALREADY_EXISTS     => 'already exists',
            DB_ERROR_CANNOT_CREATE      => 'can not create',
            DB_ERROR_CANNOT_DELETE      => 'can not delete',
            DB_ERROR_CANNOT_DROP        => 'can not drop',
            DB_ERROR_CONSTRAINT         => 'constraint violation',
            DB_ERROR_DIVZERO            => 'division by zero',
            DB_ERROR_INVALID            => 'invalid',
            DB_ERROR_INVALID_DATE       => 'invalid date or time',
            DB_ERROR_INVALID_NUMBER     => 'invalid number',
            DB_ERROR_MISMATCH           => 'mismatch',
            DB_ERROR_NODBSELECTED       => 'no database selected',
            DB_ERROR_NOSUCHFIELD        => 'no such field',
            DB_ERROR_NOSUCHTABLE        => 'no such table',
            DB_ERROR_NOT_CAPABLE        => 'DB backend not capable',
            DB_ERROR_NOT_FOUND          => 'not found',
            DB_ERROR_NOT_LOCKED         => 'not locked',
            DB_ERROR_SYNTAX             => 'syntax error',
            DB_ERROR_UNSUPPORTED        => 'not supported',
            DB_ERROR_VALUE_COUNT_ON_ROW => 'value count on row',
            DB_ERROR_INVALID_DSN        => 'invalid DSN',
            DB_ERROR_CONNECT_FAILED     => 'connect failed',
            DB_OK                       => 'no error',
            DB_ERROR_NEED_MORE_DATA     => 'insufficient data supplied',
            DB_ERROR_EXTENSION_NOT_FOUND=> 'extension not found',
            DB_ERROR_NOSUCHDB           => 'no such database',
            DB_ERROR_ACCESS_VIOLATION   => 'insufficient permissions',
        );
        if (self::isError($value)) {
            $value = $value->getCode();
        }
        return isset($messages[$value]) ? $messages[$value] : $messages[DB_ERROR];
    }

    public static function parseDSN($dsn)
    {
        if (is_array($dsn)) {
            return array_merge(array(
                'phptype'  => false,
                'dbsyntax' => false,
                'username' => false,
                'password' => false,
                'protocol' => false,
                'hostspec' => false,
                'port'     => false,
                'socket'   => false,
                'database' => false,
            ), $dsn);
        }

        $parsed = array(
            'phptype'  => false,
            'dbsyntax' => false,
            'username' => false,
            'password' => false,
            'protocol' => false,
            'hostspec' => false,
            'port'     => false,
            'socket'   => false,
            'database' => false,
        );

        $str = (string)$dsn;
        $pos = strpos($str, '://');
        if ($pos !== false) {
            $parsed['phptype'] = substr($str, 0, $pos);
            $parsed['dbsyntax'] = $parsed['phptype'];
            $str = substr($str, $pos + 3);
        } else {
            $parsed['phptype'] = $str;
            $parsed['dbsyntax'] = $str;
            return $parsed;
        }

        // Split user[:pass]@host/db
        $at = strrpos($str, '@');
        if ($at !== false) {
            $cred = substr($str, 0, $at);
            $str = substr($str, $at + 1);
            $col = strpos($cred, ':');
            if ($col !== false) {
                $parsed['username'] = rawurldecode(substr($cred, 0, $col));
                $parsed['password'] = rawurldecode(substr($cred, $col + 1));
            } else {
                $parsed['username'] = rawurldecode($cred);
            }
        }

        // Handle unix(/path/to/sock)/dbname
        if (preg_match('#^unix\(([^)]+)\)(?:/(.*))?$#', $str, $m)) {
            $parsed['protocol'] = 'unix';
            $parsed['socket'] = $m[1];
            $rest = isset($m[2]) ? $m[2] : '';
        } else {
            $slash = strpos($str, '/');
            if ($slash !== false) {
                $hostpart = substr($str, 0, $slash);
                $rest = substr($str, $slash + 1);
            } else {
                $hostpart = $str;
                $rest = '';
            }
            if (preg_match('#^tcp\(([^)]+)\)$#', $hostpart, $m)) {
                $parsed['protocol'] = 'tcp';
                $hostpart = $m[1];
            } else {
                $parsed['protocol'] = 'tcp';
            }
            $col = strpos($hostpart, ':');
            if ($col !== false) {
                $parsed['hostspec'] = rawurldecode(substr($hostpart, 0, $col));
                $parsed['port'] = rawurldecode(substr($hostpart, $col + 1));
            } else {
                $parsed['hostspec'] = rawurldecode($hostpart);
            }
        }

        if ($rest !== '') {
            $q = strpos($rest, '?');
            if ($q !== false) {
                $parsed['database'] = rawurldecode(substr($rest, 0, $q));
                parse_str(substr($rest, $q + 1), $opts);
                foreach ($opts as $k => $v) {
                    $parsed[$k] = $v;
                }
            } else {
                $parsed['database'] = rawurldecode($rest);
            }
        }

        return $parsed;
    }

    /**
     * Dispatch DB::connect() via __callStatic so legacy subclasses such as
     * `class LegacyDB extends DB { function connect($dsn) { return DB::connect($dsn); } }`
     * do not trigger PHP 8's fatal "Cannot make static method DB::connect() non static".
     */
    public static function __callStatic($name, $arguments)
    {
        if (strtolower($name) === 'connect') {
            $dsn = array_key_exists(0, $arguments) ? $arguments[0] : null;
            $options = array_key_exists(1, $arguments) ? $arguments[1] : array();
            return self::_connect_impl($dsn, $options);
        }
        throw new Error("Call to undefined static method DB::{$name}()");
    }

    protected static function _connect_impl($dsn, $options = array())
    {
        $dsninfo = self::parseDSN($dsn);
        $type = strtolower((string)$dsninfo['phptype']);
        if ($type === 'mysql' || $type === 'mysql40' || $type === 'mysqli') {
            require_once __DIR__ . '/DB/mysql.php';
            $obj = new DB_mysql();
        } else {
            return PEAR::raiseError(null, DB_ERROR_NOT_FOUND, null, null, "Unsupported DB driver: $type", 'DB_Error', true);
        }

        if (is_array($options)) {
            foreach ($options as $opt => $val) {
                $obj->setOption($opt, $val);
            }
        }
        $persistent = (is_bool($options) ? $options : !empty($options['persistent']));
        $err = $obj->connect($dsninfo, $persistent);
        if (self::isError($err)) {
            return $err;
        }
        return $obj;
    }
}

#[AllowDynamicProperties]
abstract class DB_common extends PEAR
{
    public $fetchmode = DB_FETCHMODE_ORDERED;
    public $options = array(
        'persistent'  => false,
        'portability' => DB_PORTABILITY_NONE,
    );
    public $last_query = '';
    public $prepared_queries = array();

    public function __construct()
    {
        parent::__construct('DB_Error');
    }

    public function setOption($option, $value)
    {
        $this->options[$option] = $value;
        return DB_OK;
    }

    public function getOption($option)
    {
        return isset($this->options[$option]) ? $this->options[$option] : null;
    }

    public function setFetchMode($fetchmode, $object_class = 'stdClass')
    {
        $this->fetchmode = $fetchmode;
        return DB_OK;
    }

    public function escapeSimple($str)
    {
        return str_replace("'", "''", (string)$str);
    }

    public function quoteSmart($in)
    {
        if (is_int($in) || is_double($in)) {
            return $in;
        }
        if (is_bool($in)) {
            return $in ? 1 : 0;
        }
        if ($in === null) {
            return 'NULL';
        }
        return "'" . $this->escapeSimple($in) . "'";
    }

    public function prepare($query)
    {
        $tokens = preg_split('/((?<!\\\)[&?!])/', (string)$query, -1, PREG_SPLIT_DELIM_CAPTURE);
        $id = count($this->prepared_queries) + 1;
        $this->prepared_queries[$id] = $tokens;
        return $id;
    }

    public function executeEmulateQuery($stmt, $data = array())
    {
        if (!isset($this->prepared_queries[$stmt])) {
            return $this->raiseError(DB_ERROR_INVALID);
        }
        $data = (array)$data;
        $tokens = $this->prepared_queries[$stmt];
        $real = '';
        $idx = 0;
        $vals = array_values($data);
        foreach ($tokens as $tok) {
            if ($tok === '?') {
                if (!array_key_exists($idx, $vals)) {
                    return $this->raiseError(DB_ERROR_NEED_MORE_DATA);
                }
                $real .= $this->quoteSmart($vals[$idx++]);
            } elseif ($tok === '!') {
                if (!array_key_exists($idx, $vals)) {
                    return $this->raiseError(DB_ERROR_NEED_MORE_DATA);
                }
                $real .= $vals[$idx++];
            } elseif ($tok === '&') {
                if (!array_key_exists($idx, $vals)) {
                    return $this->raiseError(DB_ERROR_NEED_MORE_DATA);
                }
                $real .= $this->quoteSmart(@file_get_contents($vals[$idx++]));
            } else {
                $real .= $tok;
            }
        }
        return $real;
    }

    public function execute($stmt, $data = array())
    {
        $real = $this->executeEmulateQuery($stmt, $data);
        if (DB::isError($real)) {
            return $real;
        }
        return $this->query($real);
    }

    public function query($query, $params = array())
    {
        if (!empty($params)) {
            $stmt = $this->prepare($query);
            return $this->execute($stmt, $params);
        }
        $res = $this->simpleQuery($query);
        if (DB::isError($res) || $res === DB_OK) {
            return $res;
        }
        return new DB_result($this, $res);
    }

    public function getOne($query, $params = array())
    {
        $res = $this->query($query, $params);
        if (DB::isError($res)) return $res;
        $row = $res->fetchRow(DB_FETCHMODE_ORDERED);
        $res->free();
        if (DB::isError($row)) return $row;
        return is_array($row) && array_key_exists(0, $row) ? $row[0] : null;
    }

    public function getRow($query, $params = array(), $fetchmode = DB_FETCHMODE_DEFAULT)
    {
        if (!is_array($params)) {
            $fetchmode = $params;
            $params = array();
        }
        $res = $this->query($query, $params);
        if (DB::isError($res)) return $res;
        $row = $res->fetchRow($fetchmode);
        $res->free();
        return $row;
    }

    public function getCol($query, $col = 0, $params = array())
    {
        $res = $this->query($query, $params);
        if (DB::isError($res)) return $res;
        $out = array();
        $mode = is_int($col) ? DB_FETCHMODE_ORDERED : DB_FETCHMODE_ASSOC;
        while (($row = $res->fetchRow($mode)) !== null) {
            if (DB::isError($row)) { $res->free(); return $row; }
            $out[] = isset($row[$col]) ? $row[$col] : null;
        }
        $res->free();
        return $out;
    }

    public function getAll($query, $params = array(), $fetchmode = DB_FETCHMODE_DEFAULT)
    {
        if (!is_array($params)) {
            $fetchmode = $params;
            $params = array();
        }
        $res = $this->query($query, $params);
        if (DB::isError($res)) return $res;
        $out = array();
        while (($row = $res->fetchRow($fetchmode)) !== null) {
            if (DB::isError($row)) { $res->free(); return $row; }
            $out[] = $row;
        }
        $res->free();
        return $out;
    }

    public function autoExecute($table, $fields_values, $mode = DB_AUTOQUERY_INSERT, $where = false)
    {
        if ($mode === DB_AUTOQUERY_INSERT) {
            $cols = implode(', ', array_keys($fields_values));
            $placeholders = implode(', ', array_fill(0, count($fields_values), '?'));
            $sql = "INSERT INTO $table ($cols) VALUES ($placeholders)";
        } else {
            $sets = array();
            foreach (array_keys($fields_values) as $col) {
                $sets[] = "$col = ?";
            }
            $sql = "UPDATE $table SET " . implode(', ', $sets);
            if ($where) {
                $sql .= " WHERE $where";
            }
        }
        return $this->query($sql, array_values($fields_values));
    }

    abstract public function connect($dsn, $persistent = false);
    abstract public function disconnect();
    abstract public function simpleQuery($query);
    abstract public function fetchInto($result, &$arr, $fetchmode, $rownum = null);
    abstract public function numCols($result);
    abstract public function numRows($result);
    abstract public function affectedRows();
    abstract public function freeResult($result);
}

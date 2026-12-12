<?php
/**
 * PHP 8.4-compatible PEAR::DB mysql driver using native mysql40.so (libmysqlclient.so.12)
 */

require_once __DIR__ . '/../DB.php';

#[AllowDynamicProperties]
class DB_mysql extends DB_common
{
    public $phptype = 'mysql';
    public $dbsyntax = 'mysql';
    public $connection = null;
    public $dsn = array();

    public function connect($dsn, $persistent = false)
    {
        if (!function_exists('mysql_connect')) {
            return PEAR::raiseError(null, DB_ERROR_EXTENSION_NOT_FOUND, null, null, 'mysql40.so extension is not loaded', 'DB_Error', true);
        }

        $this->dsn = $dsn;
        $host = '';
        if (!empty($dsn['protocol']) && $dsn['protocol'] === 'unix') {
            $host = ':' . (!empty($dsn['socket']) ? $dsn['socket'] : '/var/lib/mysql/mysqld.sock');
        } else {
            $host = !empty($dsn['hostspec']) ? $dsn['hostspec'] : 'localhost';
            if (!empty($dsn['port'])) {
                $host .= ':' . $dsn['port'];
            }
        }

        $user = ($dsn['username'] !== false) ? $dsn['username'] : null;
        $pass = ($dsn['password'] !== false) ? $dsn['password'] : null;

        if ($persistent) {
            $conn = @mysql_pconnect($host, $user, $pass);
        } else {
            $conn = @mysql_connect($host, $user, $pass, true);
        }

        if (!$conn) {
            return $this->mysqlRaiseError(DB_ERROR_CONNECT_FAILED);
        }
        $this->connection = $conn;

        if (!empty($dsn['database'])) {
            if (!@mysql_select_db($dsn['database'], $this->connection)) {
                return $this->mysqlRaiseError(DB_ERROR_NOSUCHDB);
            }
        }

        return DB_OK;
    }

    public function disconnect()
    {
        if ($this->connection) {
            $ret = @mysql_close($this->connection);
            $this->connection = null;
            return $ret;
        }
        return true;
    }

    public function escapeSimple($str)
    {
        if ($this->connection) {
            return mysql_real_escape_string((string)$str, $this->connection);
        }
        return mysql_escape_string((string)$str);
    }

    public function simpleQuery($query)
    {
        $this->last_query = (string)$query;
        $res = @mysql_query($this->last_query, $this->connection);
        if ($res === false) {
            return $this->mysqlRaiseError();
        }
        if ($res === true) {
            return DB_OK;
        }
        return $res;
    }

    public function fetchInto($result, &$arr, $fetchmode, $rownum = null)
    {
        if ($rownum !== null) {
            if (!@mysql_data_seek($result, (int)$rownum)) {
                return null;
            }
        }
        if ($fetchmode & DB_FETCHMODE_ASSOC || $fetchmode === DB_FETCHMODE_OBJECT) {
            $arr = @mysql_fetch_assoc($result);
        } else {
            $arr = @mysql_fetch_row($result);
        }
        if ($arr === false) {
            $errno = @mysql_errno($this->connection);
            if ($errno) {
                return $this->mysqlRaiseError();
            }
            return null;
        }
        return DB_OK;
    }

    public function numCols($result)
    {
        $cols = @mysql_num_fields($result);
        return ($cols === false) ? $this->mysqlRaiseError() : $cols;
    }

    public function numRows($result)
    {
        $rows = @mysql_num_rows($result);
        return ($rows === false) ? $this->mysqlRaiseError() : $rows;
    }

    public function affectedRows()
    {
        return @mysql_affected_rows($this->connection);
    }

    public function freeResult($result)
    {
        return @mysql_free_result($result);
    }

    public function mysqlRaiseError($errno = null)
    {
        $native_code = $this->connection ? @mysql_errno($this->connection) : @mysql_errno();
        $native_msg  = $this->connection ? @mysql_error($this->connection) : @mysql_error();
        if ($errno === null) {
            $errno = DB_ERROR;
            if ($native_code === 1049) $errno = DB_ERROR_NOSUCHDB;
            elseif ($native_code === 1062) $errno = DB_ERROR_ALREADY_EXISTS;
            elseif ($native_code === 1064) $errno = DB_ERROR_SYNTAX;
            elseif ($native_code === 1146) $errno = DB_ERROR_NOSUCHTABLE;
            elseif ($native_code === 1054) $errno = DB_ERROR_NOSUCHFIELD;
            elseif ($native_code === 1044 || $native_code === 1045) $errno = DB_ERROR_ACCESS_VIOLATION;
        }
        return PEAR::raiseError(null, $errno, null, null, "[nativecode=$native_code ** $native_msg] ** {$this->last_query}", 'DB_Error', true);
    }
}

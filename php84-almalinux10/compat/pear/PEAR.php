<?php
/**
 * PHP 8.4-compatible PEAR base class + PEAR_Error (drop-in for legacy PEAR::DB apps)
 */

if (!defined('PEAR_ERROR_RETURN'))    define('PEAR_ERROR_RETURN', 1);
if (!defined('PEAR_ERROR_PRINT'))     define('PEAR_ERROR_PRINT', 2);
if (!defined('PEAR_ERROR_TRIGGER'))   define('PEAR_ERROR_TRIGGER', 4);
if (!defined('PEAR_ERROR_DIE'))       define('PEAR_ERROR_DIE', 8);
if (!defined('PEAR_ERROR_CALLBACK'))  define('PEAR_ERROR_CALLBACK', 16);
if (!defined('PEAR_ERROR_EXCEPTION')) define('PEAR_ERROR_EXCEPTION', 32);

#[AllowDynamicProperties]
class PEAR
{
    public $_default_error_mode = PEAR_ERROR_RETURN;
    public $_default_error_options = null;
    public $_error_class = 'PEAR_Error';

    public function __construct($error_class = null)
    {
        if ($error_class !== null) {
            $this->_error_class = $error_class;
        }
    }

    public static function isError($data, $code = null)
    {
        if (!($data instanceof PEAR_Error)) {
            return false;
        }
        if ($code === null) {
            return true;
        }
        if (is_string($code)) {
            return $data->getMessage() === $code;
        }
        return $data->getCode() === $code;
    }

    public static function raiseError(
        $message = null,
        $code = null,
        $mode = null,
        $options = null,
        $userinfo = null,
        $error_class = null,
        $skipmsg = false
    ) {
        if ($message instanceof PEAR_Error) {
            return $message;
        }
        $ec = $error_class ?: 'PEAR_Error';
        if ($skipmsg) {
            $err = new $ec($code, $mode, $options, $userinfo);
        } else {
            $err = new $ec($message, $code, $mode, $options, $userinfo);
        }
        return $err;
    }

    public function setErrorHandling($mode = null, $options = null)
    {
        $this->_default_error_mode = $mode;
        $this->_default_error_options = $options;
    }
}

#[AllowDynamicProperties]
class PEAR_Error
{
    public $error_message_prefix = '';
    public $mode = PEAR_ERROR_RETURN;
    public $level = E_USER_NOTICE;
    public $code = -1;
    public $message = '';
    public $userinfo = '';
    public $backtrace = null;

    public function __construct(
        $message = 'unknown error',
        $code = null,
        $mode = null,
        $options = null,
        $userinfo = null
    ) {
        if ($mode === null) {
            $mode = PEAR_ERROR_RETURN;
        }
        $this->message = (string)$message;
        $this->code = $code;
        $this->mode = $mode;
        $this->userinfo = $userinfo;

        if ($mode & PEAR_ERROR_CALLBACK && is_callable($options)) {
            call_user_func($options, $this);
        } else {
            if ($mode & PEAR_ERROR_PRINT) {
                $fmt = is_string($options) ? $options : '%s';
                printf($fmt, $this->getMessage());
            }
            if ($mode & PEAR_ERROR_TRIGGER) {
                trigger_error($this->getMessage(), is_int($options) ? $options : E_USER_NOTICE);
            }
            if ($mode & PEAR_ERROR_DIE) {
                $fmt = is_string($options) ? $options : '%s';
                die(sprintf($fmt, $this->getMessage()));
            }
            if ($mode & PEAR_ERROR_EXCEPTION) {
                throw new Exception($this->getMessage(), (int)$this->code);
            }
        }
    }

    public function getCode()     { return $this->code; }
    public function getMessage()  { return $this->error_message_prefix . $this->message; }
    public function getUserInfo() { return $this->userinfo; }
    public function getDebugInfo(){ return $this->userinfo; }
    public function toString()    { return '[' . strtolower(get_class($this)) . ': message="' . $this->message . '" code=' . $this->code . ']'; }
    public function __toString()  { return $this->toString(); }
}

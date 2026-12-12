#ifndef PHP_MYSQL40_H
#define PHP_MYSQL40_H

extern zend_module_entry mysql40_module_entry;
#define phpext_mysql40_ptr &mysql40_module_entry

#define PHP_MYSQL40_VERSION "1.0.1"

#ifdef ZTS
#include "TSRM.h"
#endif

#include <mysql.h>
#include <errmsg.h>

#define PHP_MYSQL40_ASSOC  1
#define PHP_MYSQL40_NUM    2
#define PHP_MYSQL40_BOTH   (PHP_MYSQL40_ASSOC | PHP_MYSQL40_NUM)

typedef struct _php_mysql40_conn {
	MYSQL conn;
	zend_bool connected;
	zend_bool persistent;
	zend_string *hash_key;
} php_mysql40_conn;

typedef struct _php_mysql40_res {
	MYSQL_RES *res;
	zend_bool unbuffered;
} php_mysql40_res;

ZEND_BEGIN_MODULE_GLOBALS(mysql40)
	zend_resource *default_link;
	HashTable open_links;
	zend_bool open_links_active;
	zend_long num_links;
	zend_long num_persistent;
	zend_long connect_timeout;
	zend_bool allow_persistent;
	zend_bool trace_mode;
	char *default_host;
	char *default_user;
	char *default_password;
	char *default_socket;
	char *default_port;
	char *default_charset;
	char *last_connect_error;
	unsigned int last_connect_errno;
ZEND_END_MODULE_GLOBALS(mysql40)

ZEND_EXTERN_MODULE_GLOBALS(mysql40)

#define MYSQL40_G(v) ZEND_MODULE_GLOBALS_ACCESSOR(mysql40, v)

#endif /* PHP_MYSQL40_H */

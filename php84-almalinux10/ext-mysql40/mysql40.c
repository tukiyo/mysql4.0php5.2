/*
 * mysql40 — Native PHP 8.4 extension wrapping MySQL 4.0 libmysqlclient.so.12
 *
 * Provides the classic PHP 5.2 ext/mysql (mysql_*) API natively in PHP 8.4 so
 * legacy applications can connect directly to MySQL 4.0 (including old 16-byte
 * password auth, ujis/sjis charsets, and Y2106 timestamps) with minimal or zero
 * code changes.
 *
 * Deliberately PHP 5.2-lenient on null/false arguments (emitting E_WARNING and
 * returning false instead of fatal PHP 8 TypeError) to simplify migration.
 */

#ifdef HAVE_CONFIG_H
#include "config.h"
#endif

#include "php.h"
#include "php_ini.h"
#include "ext/standard/info.h"
#include "zend_smart_str.h"
#include "php_mysql40.h"

#include <ctype.h>
#include <string.h>
#include <stdlib.h>

ZEND_DECLARE_MODULE_GLOBALS(mysql40)

static int le_link;
static int le_plink;
static int le_result;

/* {{{ Forward declarations */
static void php_mysql40_set_default_link(zend_resource *res);
static php_mysql40_conn *php_mysql40_get_conn(zval *zlink, zend_bool auto_connect);
static void php_mysql40_do_connect(INTERNAL_FUNCTION_PARAMETERS, zend_bool persistent);
static void php_mysql40_do_query_general(const char *query, size_t query_len, php_mysql40_conn *conn, zend_bool use_store, zval *return_value);
static void php_mysql40_fetch_hash(INTERNAL_FUNCTION_PARAMETERS, zend_long result_type, zend_long expected_args, zend_bool into_object);
/* }}} */

/* {{{ Resource destructors */
static void php_mysql40_close_link(zend_resource *rsrc)
{
	php_mysql40_conn *conn = (php_mysql40_conn *)rsrc->ptr;
	if (!conn) {
		return;
	}
	rsrc->ptr = NULL;
	if (conn->hash_key) {
		if (MYSQL40_G(open_links_active)) {
			zval *existing = zend_hash_find(&MYSQL40_G(open_links), conn->hash_key);
			if (existing && Z_TYPE_P(existing) == IS_PTR && Z_PTR_P(existing) == rsrc) {
				zend_hash_del(&MYSQL40_G(open_links), conn->hash_key);
			}
		}
		zend_string_release(conn->hash_key);
		conn->hash_key = NULL;
	}
	if (conn->connected) {
		mysql_close(&conn->conn);
		conn->connected = 0;
	}
	if (MYSQL40_G(num_links) > 0) {
		MYSQL40_G(num_links)--;
	}
	efree(conn);
}

static void php_mysql40_close_plink(zend_resource *rsrc)
{
	php_mysql40_conn *conn = (php_mysql40_conn *)rsrc->ptr;
	if (!conn) {
		return;
	}
	rsrc->ptr = NULL;
	if (conn->connected) {
		mysql_close(&conn->conn);
		conn->connected = 0;
	}
	if (MYSQL40_G(num_persistent) > 0) {
		MYSQL40_G(num_persistent)--;
	}
	pefree(conn, 1);
}

static void php_mysql40_free_result(zend_resource *rsrc)
{
	php_mysql40_res *mres = (php_mysql40_res *)rsrc->ptr;
	if (!mres) {
		return;
	}
	rsrc->ptr = NULL;
	if (mres->res) {
		mysql_free_result(mres->res);
		mres->res = NULL;
	}
	efree(mres);
}
/* }}} */

/* {{{ INI entries */
PHP_INI_BEGIN()
	STD_PHP_INI_BOOLEAN("mysql.allow_persistent", "1", PHP_INI_SYSTEM, OnUpdateBool, allow_persistent, zend_mysql40_globals, mysql40_globals)
	STD_PHP_INI_ENTRY("mysql.connect_timeout", "60", PHP_INI_ALL, OnUpdateLong, connect_timeout, zend_mysql40_globals, mysql40_globals)
	STD_PHP_INI_ENTRY("mysql.default_host", NULL, PHP_INI_ALL, OnUpdateString, default_host, zend_mysql40_globals, mysql40_globals)
	STD_PHP_INI_ENTRY("mysql.default_user", NULL, PHP_INI_ALL, OnUpdateString, default_user, zend_mysql40_globals, mysql40_globals)
	STD_PHP_INI_ENTRY("mysql.default_password", NULL, PHP_INI_ALL, OnUpdateString, default_password, zend_mysql40_globals, mysql40_globals)
	STD_PHP_INI_ENTRY("mysql.default_socket", "/var/lib/mysql/mysqld.sock", PHP_INI_ALL, OnUpdateString, default_socket, zend_mysql40_globals, mysql40_globals)
	STD_PHP_INI_ENTRY("mysql.default_port", NULL, PHP_INI_ALL, OnUpdateString, default_port, zend_mysql40_globals, mysql40_globals)
	STD_PHP_INI_ENTRY("mysql.default_charset", NULL, PHP_INI_ALL, OnUpdateString, default_charset, zend_mysql40_globals, mysql40_globals)
	STD_PHP_INI_BOOLEAN("mysql.trace_mode", "0", PHP_INI_ALL, OnUpdateBool, trace_mode, zend_mysql40_globals, mysql40_globals)
PHP_INI_END()
/* }}} */

/* {{{ Helper functions */
static void php_mysql40_set_connect_error(MYSQL *m)
{
	if (MYSQL40_G(last_connect_error)) {
		efree(MYSQL40_G(last_connect_error));
		MYSQL40_G(last_connect_error) = NULL;
	}
	if (m) {
		MYSQL40_G(last_connect_errno) = mysql_errno(m);
		const char *err = mysql_error(m);
		if (err && err[0] != '\0') {
			MYSQL40_G(last_connect_error) = estrdup(err);
		}
	} else {
		MYSQL40_G(last_connect_errno) = 0;
	}
}

static void php_mysql40_set_default_link(zend_resource *res)
{
	if (MYSQL40_G(default_link) == res) {
		return;
	}
	if (MYSQL40_G(default_link)) {
		zend_resource *old = MYSQL40_G(default_link);
		MYSQL40_G(default_link) = NULL;
		zend_list_delete(old);
	}
	if (res) {
		GC_ADDREF(res);
		MYSQL40_G(default_link) = res;
	}
}

static void php_mysql40_parse_host(const char *host_and_port, char **host_out, unsigned int *port_out, char **socket_out)
{
	*host_out = NULL;
	*port_out = 0;
	*socket_out = NULL;

	if (MYSQL40_G(default_port) && MYSQL40_G(default_port)[0] != '\0') {
		*port_out = (unsigned int)atoi(MYSQL40_G(default_port));
	}
	if (MYSQL40_G(default_socket) && MYSQL40_G(default_socket)[0] != '\0') {
		*socket_out = estrdup(MYSQL40_G(default_socket));
	}

	if (!host_and_port || host_and_port[0] == '\0') {
		if (MYSQL40_G(default_host) && MYSQL40_G(default_host)[0] != '\0') {
			host_and_port = MYSQL40_G(default_host);
		} else {
			return;
		}
	}

	const char *colon = strchr(host_and_port, ':');
	if (colon) {
		size_t hlen = (size_t)(colon - host_and_port);
		if (hlen > 0) {
			*host_out = estrndup(host_and_port, hlen);
		}
		const char *after = colon + 1;
		if (after[0] == '/') {
			if (*socket_out) {
				efree(*socket_out);
			}
			*socket_out = estrdup(after);
		} else if (after[0] != '\0') {
			*port_out = (unsigned int)atoi(after);
		}
	} else {
		*host_out = estrdup(host_and_port);
	}
}

static zend_resource *php_mysql40_connect_internal(
	const char *host_and_port,
	const char *user,
	const char *passwd,
	zend_bool new_link,
	zend_long client_flags,
	zend_bool persistent)
{
	char *host = NULL;
	char *socket = NULL;
	unsigned int port = 0;
	unsigned int timeout;
	zend_string *hash_key = NULL;
	php_mysql40_conn *conn = NULL;
	zend_resource *rsrc = NULL;

	if (!MYSQL40_G(allow_persistent)) {
		persistent = 0;
	}

	php_mysql40_parse_host(host_and_port, &host, &port, &socket);

	if (!user) {
		user = MYSQL40_G(default_user);
	}
	if (!passwd) {
		passwd = MYSQL40_G(default_password);
	}

	hash_key = zend_strpprintf(0, "mysql40_%s_%u_%s_%s_%s_" ZEND_LONG_FMT,
		host ? host : "",
		port,
		socket ? socket : "",
		user ? user : "",
		passwd ? passwd : "",
		client_flags);

	if (persistent) {
		zend_resource *le = zend_hash_find_ptr(&EG(persistent_list), hash_key);
		if (le && le->type == le_plink && le->ptr) {
			conn = (php_mysql40_conn *)le->ptr;
			if (conn->connected && mysql_ping(&conn->conn) == 0) {
				rsrc = zend_register_resource(conn, le_plink);
				/* Bump persistent ref so closing request resource doesn't destroy plink */
				php_mysql40_set_default_link(rsrc);
				zend_string_release(hash_key);
				if (host) efree(host);
				if (socket) efree(socket);
				return rsrc;
			}
			/* Stale persistent link — reconnect in place */
			if (conn->connected) {
				mysql_close(&conn->conn);
				conn->connected = 0;
			}
			mysql_init(&conn->conn);
			if (MYSQL40_G(connect_timeout) > 0) {
				timeout = (unsigned int)MYSQL40_G(connect_timeout);
				mysql_options(&conn->conn, MYSQL_OPT_CONNECT_TIMEOUT, (const char *)&timeout);
			}
			if (MYSQL40_G(default_charset) && MYSQL40_G(default_charset)[0] != '\0') {
				mysql_options(&conn->conn, MYSQL_SET_CHARSET_NAME, MYSQL40_G(default_charset));
			}
			if (!mysql_real_connect(&conn->conn, host, user, passwd, NULL, port, socket, (unsigned long)client_flags)) {
				php_mysql40_set_connect_error(&conn->conn);
				php_error_docref(NULL, E_WARNING, "%s", mysql_error(&conn->conn));
				zend_string_release(hash_key);
				if (host) efree(host);
				if (socket) efree(socket);
				return NULL;
			}
			conn->connected = 1;
			php_mysql40_set_connect_error(NULL);
			rsrc = zend_register_resource(conn, le_plink);
			php_mysql40_set_default_link(rsrc);
			zend_string_release(hash_key);
			if (host) efree(host);
			if (socket) efree(socket);
			return rsrc;
		}
	} else if (!new_link && MYSQL40_G(open_links_active)) {
		zval *existing = zend_hash_find(&MYSQL40_G(open_links), hash_key);
		if (existing && Z_TYPE_P(existing) == IS_PTR) {
			zend_resource *existing_res = (zend_resource *)Z_PTR_P(existing);
			if (existing_res && existing_res->ptr && existing_res->type == le_link) {
				php_mysql40_conn *econn = (php_mysql40_conn *)existing_res->ptr;
				if (econn->connected) {
					GC_ADDREF(existing_res);
					php_mysql40_set_default_link(existing_res);
					zend_string_release(hash_key);
					if (host) efree(host);
					if (socket) efree(socket);
					return existing_res;
				}
			}
		}
	}

	if (persistent) {
		conn = (php_mysql40_conn *)pecalloc(1, sizeof(php_mysql40_conn), 1);
		conn->persistent = 1;
	} else {
		conn = (php_mysql40_conn *)ecalloc(1, sizeof(php_mysql40_conn));
		conn->persistent = 0;
	}

	mysql_init(&conn->conn);
	if (MYSQL40_G(connect_timeout) > 0) {
		timeout = (unsigned int)MYSQL40_G(connect_timeout);
		mysql_options(&conn->conn, MYSQL_OPT_CONNECT_TIMEOUT, (const char *)&timeout);
	}
	if (MYSQL40_G(default_charset) && MYSQL40_G(default_charset)[0] != '\0') {
		mysql_options(&conn->conn, MYSQL_SET_CHARSET_NAME, MYSQL40_G(default_charset));
	}

	if (!mysql_real_connect(&conn->conn, host, user, passwd, NULL, port, socket, (unsigned long)client_flags)) {
		php_mysql40_set_connect_error(&conn->conn);
		php_error_docref(NULL, E_WARNING, "%s", mysql_error(&conn->conn));
		if (persistent) {
			pefree(conn, 1);
		} else {
			efree(conn);
		}
		zend_string_release(hash_key);
		if (host) efree(host);
		if (socket) efree(socket);
		return NULL;
	}

	conn->connected = 1;
	php_mysql40_set_connect_error(NULL);

	if (persistent) {
		zend_resource *new_le = zend_register_persistent_resource_ex(zend_string_copy(hash_key), conn, le_plink);
		(void)new_le;
		MYSQL40_G(num_persistent)++;
		rsrc = zend_register_resource(conn, le_plink);
		zend_string_release(hash_key);
	} else {
		rsrc = zend_register_resource(conn, le_link);
		conn->hash_key = hash_key; /* transfers ownership */
		if (MYSQL40_G(open_links_active)) {
			zend_hash_update_ptr(&MYSQL40_G(open_links), hash_key, rsrc);
		}
		MYSQL40_G(num_links)++;
	}

	php_mysql40_set_default_link(rsrc);
	if (host) efree(host);
	if (socket) efree(socket);
	return rsrc;
}

static php_mysql40_conn *php_mysql40_get_conn(zval *zlink, zend_bool auto_connect)
{
	zend_resource *res = NULL;
	php_mysql40_conn *conn = NULL;

	if (zlink != NULL && Z_TYPE_P(zlink) != IS_NULL) {
		if (Z_TYPE_P(zlink) != IS_RESOURCE) {
			php_error_docref(NULL, E_WARNING, "supplied argument is not a valid MySQL-Link resource");
			return NULL;
		}
		res = Z_RES_P(zlink);
	} else {
		res = MYSQL40_G(default_link);
		if (!res && auto_connect) {
			res = php_mysql40_connect_internal(NULL, NULL, NULL, 0, 0, 0);
			if (res) {
				/* php_mysql40_connect_internal returned a ref for caller + default_link ref; drop extra caller ref */
				zend_list_delete(res);
				res = MYSQL40_G(default_link);
			}
		}
	}

	if (!res) {
		php_error_docref(NULL, E_WARNING, "No MySQL-Link resource supplied");
		return NULL;
	}

	conn = (php_mysql40_conn *)zend_fetch_resource2(res, "MySQL-Link", le_link, le_plink);
	if (!conn || !conn->connected) {
		return NULL;
	}
	return conn;
}

static php_mysql40_res *php_mysql40_get_res(zval *zres)
{
	if (!zres || Z_TYPE_P(zres) != IS_RESOURCE) {
		php_error_docref(NULL, E_WARNING, "supplied argument is not a valid MySQL result resource");
		return NULL;
	}
	return (php_mysql40_res *)zend_fetch_resource(Z_RES_P(zres), "MySQL result", le_result);
}

static void php_mysql40_return_ulonglong(my_ulonglong val, zval *return_value)
{
	if (val == (my_ulonglong)-1) {
		RETURN_LONG(-1);
	}
	if (val <= (my_ulonglong)ZEND_LONG_MAX) {
		RETURN_LONG((zend_long)val);
	} else {
		char buf[32];
		int len = snprintf(buf, sizeof(buf), "%llu", (unsigned long long)val);
		RETURN_STRINGL(buf, (size_t)len);
	}
}

static const char *php_mysql40_field_type_name(enum enum_field_types type)
{
	switch (type) {
		case FIELD_TYPE_STRING:
		case FIELD_TYPE_VAR_STRING:
			return "string";
		case FIELD_TYPE_TINY:
		case FIELD_TYPE_SHORT:
		case FIELD_TYPE_LONG:
		case FIELD_TYPE_LONGLONG:
		case FIELD_TYPE_INT24:
			return "int";
		case FIELD_TYPE_FLOAT:
		case FIELD_TYPE_DOUBLE:
		case FIELD_TYPE_DECIMAL:
			return "real";
		case FIELD_TYPE_TIMESTAMP:
			return "timestamp";
		case FIELD_TYPE_YEAR:
			return "year";
		case FIELD_TYPE_DATE:
		case FIELD_TYPE_NEWDATE:
			return "date";
		case FIELD_TYPE_TIME:
			return "time";
		case FIELD_TYPE_SET:
			return "set";
		case FIELD_TYPE_ENUM:
			return "enum";
		case FIELD_TYPE_GEOMETRY:
			return "geometry";
		case FIELD_TYPE_DATETIME:
			return "datetime";
		case FIELD_TYPE_TINY_BLOB:
		case FIELD_TYPE_MEDIUM_BLOB:
		case FIELD_TYPE_LONG_BLOB:
		case FIELD_TYPE_BLOB:
			return "blob";
		case FIELD_TYPE_NULL:
			return "null";
		default:
			return "unknown";
	}
}
/* }}} */

/* {{{ Connect / Close / Select DB */
static void php_mysql40_do_connect(INTERNAL_FUNCTION_PARAMETERS, zend_bool persistent)
{
	zval *zserver = NULL, *zuser = NULL, *zpass = NULL;
	zend_bool new_link = 0;
	zend_long client_flags = 0;
	zend_string *s_server = NULL, *s_user = NULL, *s_pass = NULL;
	const char *server = NULL, *user = NULL, *pass = NULL;
	zend_resource *rsrc = NULL;

	if (persistent) {
		if (zend_parse_parameters(ZEND_NUM_ARGS(), "|z!z!z!l", &zserver, &zuser, &zpass, &client_flags) == FAILURE) {
			RETURN_FALSE;
		}
	} else {
		if (zend_parse_parameters(ZEND_NUM_ARGS(), "|z!z!z!bl", &zserver, &zuser, &zpass, &new_link, &client_flags) == FAILURE) {
			RETURN_FALSE;
		}
	}

	if (zserver) {
		s_server = zval_get_string(zserver);
		server = ZSTR_VAL(s_server);
	}
	if (zuser) {
		s_user = zval_get_string(zuser);
		user = ZSTR_VAL(s_user);
	}
	if (zpass) {
		s_pass = zval_get_string(zpass);
		pass = ZSTR_VAL(s_pass);
	}

	rsrc = php_mysql40_connect_internal(server, user, pass, new_link, client_flags, persistent);

	if (s_server) zend_string_release(s_server);
	if (s_user)   zend_string_release(s_user);
	if (s_pass)   zend_string_release(s_pass);

	if (!rsrc) {
		RETURN_FALSE;
	}
	RETURN_RES(rsrc);
}

PHP_FUNCTION(mysql_connect)
{
	php_mysql40_do_connect(INTERNAL_FUNCTION_PARAM_PASSTHRU, 0);
}

PHP_FUNCTION(mysql_pconnect)
{
	php_mysql40_do_connect(INTERNAL_FUNCTION_PARAM_PASSTHRU, 1);
}

PHP_FUNCTION(mysql_close)
{
	zval *zlink = NULL;
	zend_resource *res = NULL;

	if (zend_parse_parameters(ZEND_NUM_ARGS(), "|z!", &zlink) == FAILURE) {
		RETURN_FALSE;
	}

	if (zlink != NULL) {
		if (Z_TYPE_P(zlink) != IS_RESOURCE) {
			php_error_docref(NULL, E_WARNING, "supplied argument is not a valid MySQL-Link resource");
			RETURN_FALSE;
		}
		res = Z_RES_P(zlink);
	} else {
		res = MYSQL40_G(default_link);
	}

	if (!res || (res->type != le_link && res->type != le_plink)) {
		php_error_docref(NULL, E_WARNING, "supplied argument is not a valid MySQL-Link resource");
		RETURN_FALSE;
	}

	if (MYSQL40_G(default_link) == res) {
		php_mysql40_set_default_link(NULL);
	}

	if (res->type == le_link) {
		zend_list_close(res);
	}
	RETURN_TRUE;
}

PHP_FUNCTION(mysql_select_db)
{
	zval *zdb = NULL, *zlink = NULL;
	zend_string *db;
	php_mysql40_conn *conn;

	if (zend_parse_parameters(ZEND_NUM_ARGS(), "z|z!", &zdb, &zlink) == FAILURE) {
		RETURN_FALSE;
	}
	conn = php_mysql40_get_conn(zlink, 1);
	if (!conn) {
		RETURN_FALSE;
	}
	db = zval_get_string(zdb);
	if (mysql_select_db(&conn->conn, ZSTR_VAL(db)) != 0) {
		zend_string_release(db);
		RETURN_FALSE;
	}
	zend_string_release(db);
	RETURN_TRUE;
}
/* }}} */

/* {{{ Queries */
static void php_mysql40_do_query_general(const char *query, size_t query_len, php_mysql40_conn *conn, zend_bool use_store, zval *return_value)
{
	MYSQL_RES *mysql_result;
	php_mysql40_res *mres;

	if (mysql_real_query(&conn->conn, query, (unsigned long)query_len) != 0) {
		if (MYSQL40_G(trace_mode)) {
			php_error_docref(NULL, E_WARNING, "%s", mysql_error(&conn->conn));
		}
		RETURN_FALSE;
	}

	if (use_store) {
		mysql_result = mysql_store_result(&conn->conn);
	} else {
		mysql_result = mysql_use_result(&conn->conn);
	}

	if (!mysql_result) {
		if (mysql_field_count(&conn->conn) == 0) {
			/* Non-SELECT query (INSERT, UPDATE, DELETE, DDL, etc.) */
			RETURN_TRUE;
		}
		if (MYSQL40_G(trace_mode)) {
			php_error_docref(NULL, E_WARNING, "%s", mysql_error(&conn->conn));
		}
		RETURN_FALSE;
	}

	mres = (php_mysql40_res *)emalloc(sizeof(php_mysql40_res));
	mres->res = mysql_result;
	mres->unbuffered = !use_store;
	RETURN_RES(zend_register_resource(mres, le_result));
}

PHP_FUNCTION(mysql_query)
{
	zval *zquery = NULL, *zlink = NULL;
	zend_string *query;
	php_mysql40_conn *conn;

	if (zend_parse_parameters(ZEND_NUM_ARGS(), "z|z!", &zquery, &zlink) == FAILURE) {
		RETURN_FALSE;
	}
	conn = php_mysql40_get_conn(zlink, 1);
	if (!conn) {
		RETURN_FALSE;
	}
	query = zval_get_string(zquery);
	php_mysql40_do_query_general(ZSTR_VAL(query), ZSTR_LEN(query), conn, 1, return_value);
	zend_string_release(query);
}

PHP_FUNCTION(mysql_unbuffered_query)
{
	zval *zquery = NULL, *zlink = NULL;
	zend_string *query;
	php_mysql40_conn *conn;

	if (zend_parse_parameters(ZEND_NUM_ARGS(), "z|z!", &zquery, &zlink) == FAILURE) {
		RETURN_FALSE;
	}
	conn = php_mysql40_get_conn(zlink, 1);
	if (!conn) {
		RETURN_FALSE;
	}
	query = zval_get_string(zquery);
	php_mysql40_do_query_general(ZSTR_VAL(query), ZSTR_LEN(query), conn, 0, return_value);
	zend_string_release(query);
}

PHP_FUNCTION(mysql_db_query)
{
	zval *zdb = NULL, *zquery = NULL, *zlink = NULL;
	zend_string *db, *query;
	php_mysql40_conn *conn;

	if (zend_parse_parameters(ZEND_NUM_ARGS(), "zz|z!", &zdb, &zquery, &zlink) == FAILURE) {
		RETURN_FALSE;
	}
	conn = php_mysql40_get_conn(zlink, 1);
	if (!conn) {
		RETURN_FALSE;
	}
	db = zval_get_string(zdb);
	if (mysql_select_db(&conn->conn, ZSTR_VAL(db)) != 0) {
		zend_string_release(db);
		RETURN_FALSE;
	}
	zend_string_release(db);
	query = zval_get_string(zquery);
	php_mysql40_do_query_general(ZSTR_VAL(query), ZSTR_LEN(query), conn, 1, return_value);
	zend_string_release(query);
}
/* }}} */

/* {{{ Fetch functions */
static void php_mysql40_fetch_hash(INTERNAL_FUNCTION_PARAMETERS, zend_long result_type, zend_long expected_args, zend_bool into_object)
{
	zval *zres = NULL;
	zend_string *class_name = NULL;
	zval *ctor_params = NULL;
	php_mysql40_res *mres;
	MYSQL_ROW row;
	unsigned long *lengths;
	unsigned int num_fields, i;
	MYSQL_FIELD *fields;
	zend_class_entry *ce = NULL;

	if (into_object) {
		if (zend_parse_parameters(ZEND_NUM_ARGS(), "z|S!a!", &zres, &class_name, &ctor_params) == FAILURE) {
			RETURN_FALSE;
		}
		if (class_name) {
			ce = zend_lookup_class(class_name);
			if (!ce) {
				php_error_docref(NULL, E_WARNING, "Could not find class '%s'", ZSTR_VAL(class_name));
				RETURN_FALSE;
			}
		} else {
			ce = zend_standard_class_def;
		}
		result_type = PHP_MYSQL40_ASSOC;
	} else if (expected_args == 2) {
		if (zend_parse_parameters(ZEND_NUM_ARGS(), "z|l", &zres, &result_type) == FAILURE) {
			RETURN_FALSE;
		}
	} else {
		if (zend_parse_parameters(ZEND_NUM_ARGS(), "z", &zres) == FAILURE) {
			RETURN_FALSE;
		}
	}

	mres = php_mysql40_get_res(zres);
	if (!mres || !mres->res) {
		RETURN_FALSE;
	}

	row = mysql_fetch_row(mres->res);
	if (!row) {
		RETURN_FALSE;
	}

	lengths = mysql_fetch_lengths(mres->res);
	num_fields = mysql_num_fields(mres->res);
	fields = mysql_fetch_fields(mres->res);

	if (into_object) {
		object_init_ex(return_value, ce);
		for (i = 0; i < num_fields; i++) {
			const char *fname = fields[i].name ? fields[i].name : "";
			if (row[i] != NULL) {
				add_property_stringl(return_value, fname, row[i], lengths ? lengths[i] : strlen(row[i]));
			} else {
				add_property_null(return_value, fname);
			}
		}
		if (ce->constructor) {
			uint32_t param_count = 0;
			zval *params = NULL;
			if (ctor_params && Z_TYPE_P(ctor_params) == IS_ARRAY) {
				HashTable *ht = Z_ARRVAL_P(ctor_params);
				param_count = zend_hash_num_elements(ht);
				if (param_count > 0) {
					zval *entry;
					uint32_t idx = 0;
					params = safe_emalloc(param_count, sizeof(zval), 0);
					ZEND_HASH_FOREACH_VAL(ht, entry) {
						ZVAL_COPY(&params[idx++], entry);
					} ZEND_HASH_FOREACH_END();
				}
			}
			zend_call_known_function(ce->constructor, Z_OBJ_P(return_value), ce, NULL, param_count, params, NULL);
			if (params) {
				uint32_t idx;
				for (idx = 0; idx < param_count; idx++) {
					zval_ptr_dtor(&params[idx]);
				}
				efree(params);
			}
		}
		return;
	}

	array_init_size(return_value, (result_type == PHP_MYSQL40_BOTH) ? num_fields * 2 : num_fields);
	for (i = 0; i < num_fields; i++) {
		zval val;
		if (row[i] != NULL) {
			ZVAL_STRINGL(&val, row[i], lengths ? lengths[i] : strlen(row[i]));
		} else {
			ZVAL_NULL(&val);
		}

		if (result_type & PHP_MYSQL40_NUM) {
			if (result_type & PHP_MYSQL40_ASSOC) {
				Z_TRY_ADDREF(val);
			}
			add_index_zval(return_value, i, &val);
		}
		if (result_type & PHP_MYSQL40_ASSOC) {
			const char *fname = fields[i].name ? fields[i].name : "";
			add_assoc_zval_ex(return_value, fname, strlen(fname), &val);
		}
	}
}

PHP_FUNCTION(mysql_fetch_row)
{
	php_mysql40_fetch_hash(INTERNAL_FUNCTION_PARAM_PASSTHRU, PHP_MYSQL40_NUM, 1, 0);
}

PHP_FUNCTION(mysql_fetch_assoc)
{
	php_mysql40_fetch_hash(INTERNAL_FUNCTION_PARAM_PASSTHRU, PHP_MYSQL40_ASSOC, 1, 0);
}

PHP_FUNCTION(mysql_fetch_array)
{
	php_mysql40_fetch_hash(INTERNAL_FUNCTION_PARAM_PASSTHRU, PHP_MYSQL40_BOTH, 2, 0);
}

PHP_FUNCTION(mysql_fetch_object)
{
	php_mysql40_fetch_hash(INTERNAL_FUNCTION_PARAM_PASSTHRU, PHP_MYSQL40_ASSOC, 3, 1);
}

PHP_FUNCTION(mysql_fetch_lengths)
{
	zval *zres = NULL;
	php_mysql40_res *mres;
	unsigned long *lengths;
	unsigned int num_fields, i;

	if (zend_parse_parameters(ZEND_NUM_ARGS(), "z", &zres) == FAILURE) {
		RETURN_FALSE;
	}
	mres = php_mysql40_get_res(zres);
	if (!mres || !mres->res) {
		RETURN_FALSE;
	}
	lengths = mysql_fetch_lengths(mres->res);
	if (!lengths) {
		RETURN_FALSE;
	}
	num_fields = mysql_num_fields(mres->res);
	array_init_size(return_value, num_fields);
	for (i = 0; i < num_fields; i++) {
		add_index_long(return_value, i, (zend_long)lengths[i]);
	}
}
/* }}} */

/* {{{ Result inspection & seek */
PHP_FUNCTION(mysql_num_rows)
{
	zval *zres = NULL;
	php_mysql40_res *mres;

	if (zend_parse_parameters(ZEND_NUM_ARGS(), "z", &zres) == FAILURE) {
		RETURN_FALSE;
	}
	mres = php_mysql40_get_res(zres);
	if (!mres || !mres->res) {
		RETURN_FALSE;
	}
	php_mysql40_return_ulonglong(mysql_num_rows(mres->res), return_value);
}

PHP_FUNCTION(mysql_num_fields)
{
	zval *zres = NULL;
	php_mysql40_res *mres;

	if (zend_parse_parameters(ZEND_NUM_ARGS(), "z", &zres) == FAILURE) {
		RETURN_FALSE;
	}
	mres = php_mysql40_get_res(zres);
	if (!mres || !mres->res) {
		RETURN_FALSE;
	}
	RETURN_LONG((zend_long)mysql_num_fields(mres->res));
}

PHP_FUNCTION(mysql_data_seek)
{
	zval *zres = NULL;
	zend_long offset = 0;
	php_mysql40_res *mres;

	if (zend_parse_parameters(ZEND_NUM_ARGS(), "zl", &zres, &offset) == FAILURE) {
		RETURN_FALSE;
	}
	mres = php_mysql40_get_res(zres);
	if (!mres || !mres->res) {
		RETURN_FALSE;
	}
	if (offset < 0 || (my_ulonglong)offset >= mysql_num_rows(mres->res)) {
		php_error_docref(NULL, E_WARNING, "Offset " ZEND_LONG_FMT " is invalid for MySQL result", offset);
		RETURN_FALSE;
	}
	mysql_data_seek(mres->res, (my_ulonglong)offset);
	RETURN_TRUE;
}

PHP_FUNCTION(mysql_result)
{
	zval *zres = NULL, *zfield = NULL;
	zend_long row_num = 0;
	php_mysql40_res *mres;
	MYSQL_ROW row;
	unsigned long *lengths;
	unsigned int num_fields, field_offset = 0;

	if (zend_parse_parameters(ZEND_NUM_ARGS(), "zl|z", &zres, &row_num, &zfield) == FAILURE) {
		RETURN_FALSE;
	}
	mres = php_mysql40_get_res(zres);
	if (!mres || !mres->res) {
		RETURN_FALSE;
	}
	if (row_num < 0 || (my_ulonglong)row_num >= mysql_num_rows(mres->res)) {
		php_error_docref(NULL, E_WARNING, "Unable to jump to row " ZEND_LONG_FMT " on MySQL result", row_num);
		RETURN_FALSE;
	}
	num_fields = mysql_num_fields(mres->res);

	if (zfield != NULL) {
		if (Z_TYPE_P(zfield) == IS_STRING) {
			const char *target = Z_STRVAL_P(zfield);
			const char *dot = strchr(target, '.');
			MYSQL_FIELD *fields = mysql_fetch_fields(mres->res);
			unsigned int i;
			zend_bool found = 0;
			for (i = 0; i < num_fields; i++) {
				if (dot) {
					size_t tlen = (size_t)(dot - target);
					if (fields[i].table && strlen(fields[i].table) == tlen &&
						strncasecmp(fields[i].table, target, tlen) == 0 &&
						fields[i].name && strcasecmp(fields[i].name, dot + 1) == 0) {
						field_offset = i;
						found = 1;
						break;
					}
				} else {
					if (fields[i].name && strcasecmp(fields[i].name, target) == 0) {
						field_offset = i;
						found = 1;
						break;
					}
				}
			}
			if (!found) {
				php_error_docref(NULL, E_WARNING, "%s not found in MySQL result", target);
				RETURN_FALSE;
			}
		} else {
			zend_long idx = zval_get_long(zfield);
			if (idx < 0 || (unsigned int)idx >= num_fields) {
				php_error_docref(NULL, E_WARNING, "Bad column offset specified");
				RETURN_FALSE;
			}
			field_offset = (unsigned int)idx;
		}
	}

	mysql_data_seek(mres->res, (my_ulonglong)row_num);
	row = mysql_fetch_row(mres->res);
	if (!row) {
		RETURN_FALSE;
	}
	lengths = mysql_fetch_lengths(mres->res);
	if (row[field_offset] == NULL) {
		RETURN_NULL();
	}
	RETURN_STRINGL(row[field_offset], lengths ? lengths[field_offset] : strlen(row[field_offset]));
}

PHP_FUNCTION(mysql_free_result)
{
	zval *zres = NULL;
	php_mysql40_res *mres;

	if (zend_parse_parameters(ZEND_NUM_ARGS(), "z", &zres) == FAILURE) {
		RETURN_FALSE;
	}
	mres = php_mysql40_get_res(zres);
	if (!mres) {
		RETURN_FALSE;
	}
	zend_list_close(Z_RES_P(zres));
	RETURN_TRUE;
}
/* }}} */

/* {{{ Field metadata */
static MYSQL_FIELD *php_mysql40_get_field(zval *zres, zend_long offset)
{
	php_mysql40_res *mres = php_mysql40_get_res(zres);
	if (!mres || !mres->res) {
		return NULL;
	}
	if (offset < 0 || (unsigned int)offset >= mysql_num_fields(mres->res)) {
		php_error_docref(NULL, E_WARNING, "Field " ZEND_LONG_FMT " is invalid for MySQL result", offset);
		return NULL;
	}
	return mysql_fetch_field_direct(mres->res, (unsigned int)offset);
}

PHP_FUNCTION(mysql_field_seek)
{
	zval *zres = NULL;
	zend_long offset = 0;
	php_mysql40_res *mres;

	if (zend_parse_parameters(ZEND_NUM_ARGS(), "zl", &zres, &offset) == FAILURE) {
		RETURN_FALSE;
	}
	mres = php_mysql40_get_res(zres);
	if (!mres || !mres->res) {
		RETURN_FALSE;
	}
	if (offset < 0 || (unsigned int)offset >= mysql_num_fields(mres->res)) {
		php_error_docref(NULL, E_WARNING, "Field " ZEND_LONG_FMT " is invalid for MySQL result", offset);
		RETURN_FALSE;
	}
	mysql_field_seek(mres->res, (MYSQL_FIELD_OFFSET)offset);
	RETURN_TRUE;
}

PHP_FUNCTION(mysql_fetch_field)
{
	zval *zres = NULL;
	zend_long offset = -1;
	php_mysql40_res *mres;
	MYSQL_FIELD *field;

	if (zend_parse_parameters(ZEND_NUM_ARGS(), "z|l", &zres, &offset) == FAILURE) {
		RETURN_FALSE;
	}
	mres = php_mysql40_get_res(zres);
	if (!mres || !mres->res) {
		RETURN_FALSE;
	}
	if (offset != -1) {
		if (offset < 0 || (unsigned int)offset >= mysql_num_fields(mres->res)) {
			php_error_docref(NULL, E_WARNING, "Bad field offset");
			RETURN_FALSE;
		}
		mysql_field_seek(mres->res, (MYSQL_FIELD_OFFSET)offset);
	}
	field = mysql_fetch_field(mres->res);
	if (!field) {
		RETURN_FALSE;
	}

	object_init(return_value);
	add_property_string(return_value, "name", field->name ? field->name : "");
	add_property_string(return_value, "table", field->table ? field->table : "");
	add_property_string(return_value, "def", field->def ? field->def : "");
	add_property_long(return_value, "max_length", (zend_long)field->max_length);
	add_property_long(return_value, "not_null", IS_NOT_NULL(field->flags) ? 1 : 0);
	add_property_long(return_value, "primary_key", IS_PRI_KEY(field->flags) ? 1 : 0);
	add_property_long(return_value, "multiple_key", (field->flags & MULTIPLE_KEY_FLAG) ? 1 : 0);
	add_property_long(return_value, "unique_key", (field->flags & UNIQUE_KEY_FLAG) ? 1 : 0);
	add_property_long(return_value, "numeric", IS_NUM(field->type) ? 1 : 0);
	add_property_long(return_value, "blob", IS_BLOB(field->flags) ? 1 : 0);
	add_property_string(return_value, "type", php_mysql40_field_type_name(field->type));
	add_property_long(return_value, "unsigned", (field->flags & UNSIGNED_FLAG) ? 1 : 0);
	add_property_long(return_value, "zerofill", (field->flags & ZEROFILL_FLAG) ? 1 : 0);
}

PHP_FUNCTION(mysql_field_name)
{
	zval *zres = NULL;
	zend_long offset = 0;
	MYSQL_FIELD *f;
	if (zend_parse_parameters(ZEND_NUM_ARGS(), "zl", &zres, &offset) == FAILURE) RETURN_FALSE;
	f = php_mysql40_get_field(zres, offset);
	if (!f) RETURN_FALSE;
	RETURN_STRING(f->name ? f->name : "");
}

PHP_FUNCTION(mysql_field_table)
{
	zval *zres = NULL;
	zend_long offset = 0;
	MYSQL_FIELD *f;
	if (zend_parse_parameters(ZEND_NUM_ARGS(), "zl", &zres, &offset) == FAILURE) RETURN_FALSE;
	f = php_mysql40_get_field(zres, offset);
	if (!f) RETURN_FALSE;
	RETURN_STRING(f->table ? f->table : "");
}

PHP_FUNCTION(mysql_field_len)
{
	zval *zres = NULL;
	zend_long offset = 0;
	MYSQL_FIELD *f;
	if (zend_parse_parameters(ZEND_NUM_ARGS(), "zl", &zres, &offset) == FAILURE) RETURN_FALSE;
	f = php_mysql40_get_field(zres, offset);
	if (!f) RETURN_FALSE;
	RETURN_LONG((zend_long)f->length);
}

PHP_FUNCTION(mysql_field_type)
{
	zval *zres = NULL;
	zend_long offset = 0;
	MYSQL_FIELD *f;
	if (zend_parse_parameters(ZEND_NUM_ARGS(), "zl", &zres, &offset) == FAILURE) RETURN_FALSE;
	f = php_mysql40_get_field(zres, offset);
	if (!f) RETURN_FALSE;
	RETURN_STRING(php_mysql40_field_type_name(f->type));
}

PHP_FUNCTION(mysql_field_flags)
{
	zval *zres = NULL;
	zend_long offset = 0;
	MYSQL_FIELD *f;
	smart_str buf = {0};

	if (zend_parse_parameters(ZEND_NUM_ARGS(), "zl", &zres, &offset) == FAILURE) RETURN_FALSE;
	f = php_mysql40_get_field(zres, offset);
	if (!f) RETURN_FALSE;

	if (f->flags & NOT_NULL_FLAG)       smart_str_appends(&buf, "not_null ");
	if (f->flags & PRI_KEY_FLAG)        smart_str_appends(&buf, "primary_key ");
	if (f->flags & UNIQUE_KEY_FLAG)     smart_str_appends(&buf, "unique_key ");
	if (f->flags & MULTIPLE_KEY_FLAG)   smart_str_appends(&buf, "multiple_key ");
	if (f->flags & BLOB_FLAG)           smart_str_appends(&buf, "blob ");
	if (f->flags & UNSIGNED_FLAG)       smart_str_appends(&buf, "unsigned ");
	if (f->flags & ZEROFILL_FLAG)       smart_str_appends(&buf, "zerofill ");
	if (f->flags & BINARY_FLAG)         smart_str_appends(&buf, "binary ");
	if (f->flags & ENUM_FLAG)           smart_str_appends(&buf, "enum ");
	if (f->flags & SET_FLAG)            smart_str_appends(&buf, "set ");
	if (f->flags & AUTO_INCREMENT_FLAG) smart_str_appends(&buf, "auto_increment ");
	if (f->flags & TIMESTAMP_FLAG)      smart_str_appends(&buf, "timestamp ");

	if (buf.s && ZSTR_LEN(buf.s) > 0) {
		ZSTR_LEN(buf.s)--;
		ZSTR_VAL(buf.s)[ZSTR_LEN(buf.s)] = '\0';
		RETURN_STR(buf.s);
	}
	smart_str_free(&buf);
	RETURN_EMPTY_STRING();
}
/* }}} */

/* {{{ Connection status, escaping, info & lists */
PHP_FUNCTION(mysql_affected_rows)
{
	zval *zlink = NULL;
	php_mysql40_conn *conn;
	if (zend_parse_parameters(ZEND_NUM_ARGS(), "|z!", &zlink) == FAILURE) RETURN_FALSE;
	conn = php_mysql40_get_conn(zlink, 0);
	if (!conn) RETURN_FALSE;
	php_mysql40_return_ulonglong(mysql_affected_rows(&conn->conn), return_value);
}

PHP_FUNCTION(mysql_insert_id)
{
	zval *zlink = NULL;
	php_mysql40_conn *conn;
	if (zend_parse_parameters(ZEND_NUM_ARGS(), "|z!", &zlink) == FAILURE) RETURN_FALSE;
	conn = php_mysql40_get_conn(zlink, 0);
	if (!conn) RETURN_FALSE;
	php_mysql40_return_ulonglong(mysql_insert_id(&conn->conn), return_value);
}

PHP_FUNCTION(mysql_errno)
{
	zval *zlink = NULL;
	php_mysql40_conn *conn;
	if (zend_parse_parameters(ZEND_NUM_ARGS(), "|z!", &zlink) == FAILURE) RETURN_FALSE;
	if (!zlink && !MYSQL40_G(default_link)) {
		RETURN_LONG((zend_long)MYSQL40_G(last_connect_errno));
	}
	conn = php_mysql40_get_conn(zlink, 0);
	if (!conn) RETURN_FALSE;
	RETURN_LONG((zend_long)mysql_errno(&conn->conn));
}

PHP_FUNCTION(mysql_error)
{
	zval *zlink = NULL;
	php_mysql40_conn *conn;
	if (zend_parse_parameters(ZEND_NUM_ARGS(), "|z!", &zlink) == FAILURE) RETURN_FALSE;
	if (!zlink && !MYSQL40_G(default_link)) {
		if (MYSQL40_G(last_connect_error)) {
			RETURN_STRING(MYSQL40_G(last_connect_error));
		}
		RETURN_EMPTY_STRING();
	}
	conn = php_mysql40_get_conn(zlink, 0);
	if (!conn) RETURN_FALSE;
	RETURN_STRING(mysql_error(&conn->conn));
}

PHP_FUNCTION(mysql_real_escape_string)
{
	zval *zstr = NULL, *zlink = NULL;
	zend_string *str, *out;
	php_mysql40_conn *conn;
	unsigned long new_len;

	if (zend_parse_parameters(ZEND_NUM_ARGS(), "z|z!", &zstr, &zlink) == FAILURE) {
		RETURN_FALSE;
	}
	conn = php_mysql40_get_conn(zlink, 1);
	if (!conn) {
		RETURN_FALSE;
	}
	str = zval_get_string(zstr);
	out = zend_string_safe_alloc(2, ZSTR_LEN(str), 0, 0);
	new_len = mysql_real_escape_string(&conn->conn, ZSTR_VAL(out), ZSTR_VAL(str), (unsigned long)ZSTR_LEN(str));
	zend_string_release(str);
	ZSTR_VAL(out)[new_len] = '\0';
	ZSTR_LEN(out) = (size_t)new_len;
	RETURN_NEW_STR(out);
}

PHP_FUNCTION(mysql_escape_string)
{
	zval *zstr = NULL;
	zend_string *str, *out;
	unsigned long new_len;

	if (zend_parse_parameters(ZEND_NUM_ARGS(), "z", &zstr) == FAILURE) {
		RETURN_FALSE;
	}
	str = zval_get_string(zstr);
	out = zend_string_safe_alloc(2, ZSTR_LEN(str), 0, 0);
	new_len = mysql_escape_string(ZSTR_VAL(out), ZSTR_VAL(str), (unsigned long)ZSTR_LEN(str));
	zend_string_release(str);
	ZSTR_VAL(out)[new_len] = '\0';
	ZSTR_LEN(out) = (size_t)new_len;
	RETURN_NEW_STR(out);
}

PHP_FUNCTION(mysql_ping)
{
	zval *zlink = NULL;
	php_mysql40_conn *conn;
	if (zend_parse_parameters(ZEND_NUM_ARGS(), "|z!", &zlink) == FAILURE) RETURN_FALSE;
	conn = php_mysql40_get_conn(zlink, 0);
	if (!conn) RETURN_FALSE;
	RETURN_BOOL(mysql_ping(&conn->conn) == 0);
}

PHP_FUNCTION(mysql_stat)
{
	zval *zlink = NULL;
	php_mysql40_conn *conn;
	const char *st;
	if (zend_parse_parameters(ZEND_NUM_ARGS(), "|z!", &zlink) == FAILURE) RETURN_FALSE;
	conn = php_mysql40_get_conn(zlink, 1);
	if (!conn) RETURN_FALSE;
	st = mysql_stat(&conn->conn);
	if (!st) RETURN_FALSE;
	RETURN_STRING(st);
}

PHP_FUNCTION(mysql_thread_id)
{
	zval *zlink = NULL;
	php_mysql40_conn *conn;
	if (zend_parse_parameters(ZEND_NUM_ARGS(), "|z!", &zlink) == FAILURE) RETURN_FALSE;
	conn = php_mysql40_get_conn(zlink, 1);
	if (!conn) RETURN_FALSE;
	RETURN_LONG((zend_long)mysql_thread_id(&conn->conn));
}

PHP_FUNCTION(mysql_info)
{
	zval *zlink = NULL;
	php_mysql40_conn *conn;
	const char *info;
	if (zend_parse_parameters(ZEND_NUM_ARGS(), "|z!", &zlink) == FAILURE) RETURN_FALSE;
	conn = php_mysql40_get_conn(zlink, 0);
	if (!conn) RETURN_FALSE;
	info = mysql_info(&conn->conn);
	if (!info) RETURN_FALSE;
	RETURN_STRING(info);
}

PHP_FUNCTION(mysql_get_client_info)
{
	ZEND_PARSE_PARAMETERS_NONE();
	RETURN_STRING(mysql_get_client_info());
}

PHP_FUNCTION(mysql_get_host_info)
{
	zval *zlink = NULL;
	php_mysql40_conn *conn;
	if (zend_parse_parameters(ZEND_NUM_ARGS(), "|z!", &zlink) == FAILURE) RETURN_FALSE;
	conn = php_mysql40_get_conn(zlink, 1);
	if (!conn) RETURN_FALSE;
	RETURN_STRING(mysql_get_host_info(&conn->conn));
}

PHP_FUNCTION(mysql_get_proto_info)
{
	zval *zlink = NULL;
	php_mysql40_conn *conn;
	if (zend_parse_parameters(ZEND_NUM_ARGS(), "|z!", &zlink) == FAILURE) RETURN_FALSE;
	conn = php_mysql40_get_conn(zlink, 1);
	if (!conn) RETURN_FALSE;
	RETURN_LONG((zend_long)mysql_get_proto_info(&conn->conn));
}

PHP_FUNCTION(mysql_get_server_info)
{
	zval *zlink = NULL;
	php_mysql40_conn *conn;
	if (zend_parse_parameters(ZEND_NUM_ARGS(), "|z!", &zlink) == FAILURE) RETURN_FALSE;
	conn = php_mysql40_get_conn(zlink, 1);
	if (!conn) RETURN_FALSE;
	RETURN_STRING(mysql_get_server_info(&conn->conn));
}

PHP_FUNCTION(mysql_client_encoding)
{
	zval *zlink = NULL;
	php_mysql40_conn *conn;
	if (zend_parse_parameters(ZEND_NUM_ARGS(), "|z!", &zlink) == FAILURE) RETURN_FALSE;
	conn = php_mysql40_get_conn(zlink, 1);
	if (!conn) RETURN_FALSE;
	RETURN_STRING(mysql_character_set_name(&conn->conn));
}

PHP_FUNCTION(mysql_set_charset)
{
	zval *zcs = NULL, *zlink = NULL;
	zend_string *cs;
	php_mysql40_conn *conn;
	char qbuf[128];
	size_t i;

	if (zend_parse_parameters(ZEND_NUM_ARGS(), "z|z!", &zcs, &zlink) == FAILURE) RETURN_FALSE;
	conn = php_mysql40_get_conn(zlink, 1);
	if (!conn) RETURN_FALSE;

	cs = zval_get_string(zcs);
	if (ZSTR_LEN(cs) == 0 || ZSTR_LEN(cs) > 48) {
		zend_string_release(cs);
		RETURN_FALSE;
	}
	for (i = 0; i < ZSTR_LEN(cs); i++) {
		unsigned char c = (unsigned char)ZSTR_VAL(cs)[i];
		if (!isalnum(c) && c != '_' && c != '-') {
			zend_string_release(cs);
			RETURN_FALSE;
		}
	}
	/* MySQL 4.0 does not have mysql_set_character_set(); issue SET CHARACTER SET */
	snprintf(qbuf, sizeof(qbuf), "SET CHARACTER SET %s", ZSTR_VAL(cs));
	zend_string_release(cs);
	RETURN_BOOL(mysql_query(&conn->conn, qbuf) == 0);
}

PHP_FUNCTION(mysql_list_dbs)
{
	zval *zlink = NULL;
	php_mysql40_conn *conn;
	MYSQL_RES *res;
	php_mysql40_res *mres;

	if (zend_parse_parameters(ZEND_NUM_ARGS(), "|z!", &zlink) == FAILURE) RETURN_FALSE;
	conn = php_mysql40_get_conn(zlink, 1);
	if (!conn) RETURN_FALSE;
	res = mysql_list_dbs(&conn->conn, NULL);
	if (!res) RETURN_FALSE;
	mres = (php_mysql40_res *)emalloc(sizeof(php_mysql40_res));
	mres->res = res;
	mres->unbuffered = 0;
	RETURN_RES(zend_register_resource(mres, le_result));
}

PHP_FUNCTION(mysql_list_tables)
{
	zval *zdb = NULL, *zlink = NULL;
	zend_string *db;
	php_mysql40_conn *conn;
	MYSQL_RES *res;
	php_mysql40_res *mres;

	if (zend_parse_parameters(ZEND_NUM_ARGS(), "z|z!", &zdb, &zlink) == FAILURE) RETURN_FALSE;
	conn = php_mysql40_get_conn(zlink, 1);
	if (!conn) RETURN_FALSE;
	db = zval_get_string(zdb);
	if (mysql_select_db(&conn->conn, ZSTR_VAL(db)) != 0) {
		zend_string_release(db);
		RETURN_FALSE;
	}
	zend_string_release(db);
	res = mysql_list_tables(&conn->conn, NULL);
	if (!res) RETURN_FALSE;
	mres = (php_mysql40_res *)emalloc(sizeof(php_mysql40_res));
	mres->res = res;
	mres->unbuffered = 0;
	RETURN_RES(zend_register_resource(mres, le_result));
}

PHP_FUNCTION(mysql_list_fields)
{
	zval *zdb = NULL, *ztable = NULL, *zlink = NULL;
	zend_string *db, *table;
	php_mysql40_conn *conn;
	MYSQL_RES *res;
	php_mysql40_res *mres;

	if (zend_parse_parameters(ZEND_NUM_ARGS(), "zz|z!", &zdb, &ztable, &zlink) == FAILURE) RETURN_FALSE;
	conn = php_mysql40_get_conn(zlink, 1);
	if (!conn) RETURN_FALSE;
	db = zval_get_string(zdb);
	if (mysql_select_db(&conn->conn, ZSTR_VAL(db)) != 0) {
		zend_string_release(db);
		RETURN_FALSE;
	}
	zend_string_release(db);
	table = zval_get_string(ztable);
	res = mysql_list_fields(&conn->conn, ZSTR_VAL(table), NULL);
	zend_string_release(table);
	if (!res) RETURN_FALSE;
	mres = (php_mysql40_res *)emalloc(sizeof(php_mysql40_res));
	mres->res = res;
	mres->unbuffered = 0;
	RETURN_RES(zend_register_resource(mres, le_result));
}

PHP_FUNCTION(mysql_list_processes)
{
	zval *zlink = NULL;
	php_mysql40_conn *conn;
	MYSQL_RES *res;
	php_mysql40_res *mres;

	if (zend_parse_parameters(ZEND_NUM_ARGS(), "|z!", &zlink) == FAILURE) RETURN_FALSE;
	conn = php_mysql40_get_conn(zlink, 1);
	if (!conn) RETURN_FALSE;
	res = mysql_list_processes(&conn->conn);
	if (!res) RETURN_FALSE;
	mres = (php_mysql40_res *)emalloc(sizeof(php_mysql40_res));
	mres->res = res;
	mres->unbuffered = 0;
	RETURN_RES(zend_register_resource(mres, le_result));
}
/* }}} */

/* {{{ Arginfo definitions (PHP 8.4 compliant) */
ZEND_BEGIN_ARG_INFO_EX(arginfo_mysql_connect, 0, 0, 0)
	ZEND_ARG_INFO(0, server)
	ZEND_ARG_INFO(0, username)
	ZEND_ARG_INFO(0, password)
	ZEND_ARG_INFO(0, new_link)
	ZEND_ARG_INFO(0, client_flags)
ZEND_END_ARG_INFO()

ZEND_BEGIN_ARG_INFO_EX(arginfo_mysql_pconnect, 0, 0, 0)
	ZEND_ARG_INFO(0, server)
	ZEND_ARG_INFO(0, username)
	ZEND_ARG_INFO(0, password)
	ZEND_ARG_INFO(0, client_flags)
ZEND_END_ARG_INFO()

ZEND_BEGIN_ARG_INFO_EX(arginfo_mysql_opt_link, 0, 0, 0)
	ZEND_ARG_INFO(0, link_identifier)
ZEND_END_ARG_INFO()

ZEND_BEGIN_ARG_INFO_EX(arginfo_mysql_void, 0, 0, 0)
ZEND_END_ARG_INFO()

ZEND_BEGIN_ARG_INFO_EX(arginfo_mysql_str_opt_link, 0, 0, 1)
	ZEND_ARG_INFO(0, value)
	ZEND_ARG_INFO(0, link_identifier)
ZEND_END_ARG_INFO()

ZEND_BEGIN_ARG_INFO_EX(arginfo_mysql_str_only, 0, 0, 1)
	ZEND_ARG_INFO(0, value)
ZEND_END_ARG_INFO()

ZEND_BEGIN_ARG_INFO_EX(arginfo_mysql_two_str_opt_link, 0, 0, 2)
	ZEND_ARG_INFO(0, arg1)
	ZEND_ARG_INFO(0, arg2)
	ZEND_ARG_INFO(0, link_identifier)
ZEND_END_ARG_INFO()

ZEND_BEGIN_ARG_INFO_EX(arginfo_mysql_res_only, 0, 0, 1)
	ZEND_ARG_INFO(0, result)
ZEND_END_ARG_INFO()

ZEND_BEGIN_ARG_INFO_EX(arginfo_mysql_fetch_array, 0, 0, 1)
	ZEND_ARG_INFO(0, result)
	ZEND_ARG_INFO(0, result_type)
ZEND_END_ARG_INFO()

ZEND_BEGIN_ARG_INFO_EX(arginfo_mysql_fetch_object, 0, 0, 1)
	ZEND_ARG_INFO(0, result)
	ZEND_ARG_INFO(0, class_name)
	ZEND_ARG_INFO(0, params)
ZEND_END_ARG_INFO()

ZEND_BEGIN_ARG_INFO_EX(arginfo_mysql_res_offset, 0, 0, 2)
	ZEND_ARG_INFO(0, result)
	ZEND_ARG_INFO(0, offset)
ZEND_END_ARG_INFO()

ZEND_BEGIN_ARG_INFO_EX(arginfo_mysql_res_opt_offset, 0, 0, 1)
	ZEND_ARG_INFO(0, result)
	ZEND_ARG_INFO(0, offset)
ZEND_END_ARG_INFO()

ZEND_BEGIN_ARG_INFO_EX(arginfo_mysql_result, 0, 0, 2)
	ZEND_ARG_INFO(0, result)
	ZEND_ARG_INFO(0, row)
	ZEND_ARG_INFO(0, field)
ZEND_END_ARG_INFO()
/* }}} */

/* {{{ Function table */
static const zend_function_entry mysql40_functions[] = {
	PHP_FE(mysql_connect,             arginfo_mysql_connect)
	PHP_FE(mysql_pconnect,            arginfo_mysql_pconnect)
	PHP_FE(mysql_close,               arginfo_mysql_opt_link)
	PHP_FE(mysql_select_db,           arginfo_mysql_str_opt_link)
	PHP_FE(mysql_query,               arginfo_mysql_str_opt_link)
	PHP_FE(mysql_unbuffered_query,    arginfo_mysql_str_opt_link)
	PHP_FE(mysql_db_query,            arginfo_mysql_two_str_opt_link)
	PHP_FE(mysql_fetch_row,           arginfo_mysql_res_only)
	PHP_FE(mysql_fetch_assoc,         arginfo_mysql_res_only)
	PHP_FE(mysql_fetch_array,         arginfo_mysql_fetch_array)
	PHP_FE(mysql_fetch_object,        arginfo_mysql_fetch_object)
	PHP_FE(mysql_fetch_lengths,       arginfo_mysql_res_only)
	PHP_FE(mysql_fetch_field,         arginfo_mysql_res_opt_offset)
	PHP_FE(mysql_num_rows,            arginfo_mysql_res_only)
	PHP_FE(mysql_num_fields,          arginfo_mysql_res_only)
	PHP_FE(mysql_data_seek,           arginfo_mysql_res_offset)
	PHP_FE(mysql_field_seek,          arginfo_mysql_res_offset)
	PHP_FE(mysql_result,              arginfo_mysql_result)
	PHP_FE(mysql_free_result,         arginfo_mysql_res_only)
	PHP_FE(mysql_field_name,          arginfo_mysql_res_offset)
	PHP_FE(mysql_field_table,         arginfo_mysql_res_offset)
	PHP_FE(mysql_field_len,           arginfo_mysql_res_offset)
	PHP_FE(mysql_field_type,          arginfo_mysql_res_offset)
	PHP_FE(mysql_field_flags,         arginfo_mysql_res_offset)
	PHP_FE(mysql_affected_rows,       arginfo_mysql_opt_link)
	PHP_FE(mysql_insert_id,           arginfo_mysql_opt_link)
	PHP_FE(mysql_errno,               arginfo_mysql_opt_link)
	PHP_FE(mysql_error,               arginfo_mysql_opt_link)
	PHP_FE(mysql_real_escape_string,  arginfo_mysql_str_opt_link)
	PHP_FE(mysql_escape_string,       arginfo_mysql_str_only)
	PHP_FE(mysql_ping,                arginfo_mysql_opt_link)
	PHP_FE(mysql_stat,                arginfo_mysql_opt_link)
	PHP_FE(mysql_thread_id,           arginfo_mysql_opt_link)
	PHP_FE(mysql_info,                arginfo_mysql_opt_link)
	PHP_FE(mysql_get_client_info,     arginfo_mysql_void)
	PHP_FE(mysql_get_host_info,       arginfo_mysql_opt_link)
	PHP_FE(mysql_get_proto_info,      arginfo_mysql_opt_link)
	PHP_FE(mysql_get_server_info,     arginfo_mysql_opt_link)
	PHP_FE(mysql_client_encoding,     arginfo_mysql_opt_link)
	PHP_FE(mysql_set_charset,         arginfo_mysql_str_opt_link)
	PHP_FE(mysql_list_dbs,            arginfo_mysql_opt_link)
	PHP_FE(mysql_list_tables,         arginfo_mysql_str_opt_link)
	PHP_FE(mysql_list_fields,         arginfo_mysql_two_str_opt_link)
	PHP_FE(mysql_list_processes,      arginfo_mysql_opt_link)
	/* Classic PHP 5.2 aliases */
	PHP_FALIAS(mysql,                 mysql_db_query,     arginfo_mysql_two_str_opt_link)
	PHP_FALIAS(mysql_fieldname,       mysql_field_name,   arginfo_mysql_res_offset)
	PHP_FALIAS(mysql_fieldtable,      mysql_field_table,  arginfo_mysql_res_offset)
	PHP_FALIAS(mysql_fieldlen,        mysql_field_len,    arginfo_mysql_res_offset)
	PHP_FALIAS(mysql_fieldtype,       mysql_field_type,   arginfo_mysql_res_offset)
	PHP_FALIAS(mysql_fieldflags,      mysql_field_flags,  arginfo_mysql_res_offset)
	PHP_FALIAS(mysql_selectdb,        mysql_select_db,    arginfo_mysql_str_opt_link)
	PHP_FALIAS(mysql_freeresult,      mysql_free_result,  arginfo_mysql_res_only)
	PHP_FALIAS(mysql_numfields,       mysql_num_fields,   arginfo_mysql_res_only)
	PHP_FALIAS(mysql_numrows,         mysql_num_rows,     arginfo_mysql_res_only)
	PHP_FALIAS(mysql_listdbs,         mysql_list_dbs,     arginfo_mysql_opt_link)
	PHP_FALIAS(mysql_listtables,      mysql_list_tables,  arginfo_mysql_str_opt_link)
	PHP_FALIAS(mysql_listfields,      mysql_list_fields,  arginfo_mysql_two_str_opt_link)
	PHP_FALIAS(mysql_db_name,         mysql_result,       arginfo_mysql_result)
	PHP_FALIAS(mysql_dbname,          mysql_result,       arginfo_mysql_result)
	PHP_FALIAS(mysql_tablename,       mysql_result,       arginfo_mysql_result)
	PHP_FALIAS(mysql_table_name,      mysql_result,       arginfo_mysql_result)
	PHP_FE_END
};
/* }}} */

/* {{{ Module lifecycle */
static PHP_GINIT_FUNCTION(mysql40)
{
	memset(mysql40_globals, 0, sizeof(*mysql40_globals));
}

PHP_MINIT_FUNCTION(mysql40)
{
	REGISTER_INI_ENTRIES();

	le_link   = zend_register_list_destructors_ex(php_mysql40_close_link, NULL, "mysql link", module_number);
	le_plink  = zend_register_list_destructors_ex(NULL, php_mysql40_close_plink, "mysql link persistent", module_number);
	le_result = zend_register_list_destructors_ex(php_mysql40_free_result, NULL, "mysql result", module_number);

	REGISTER_LONG_CONSTANT("MYSQL_ASSOC", PHP_MYSQL40_ASSOC, CONST_CS | CONST_PERSISTENT);
	REGISTER_LONG_CONSTANT("MYSQL_NUM",   PHP_MYSQL40_NUM,   CONST_CS | CONST_PERSISTENT);
	REGISTER_LONG_CONSTANT("MYSQL_BOTH",  PHP_MYSQL40_BOTH,  CONST_CS | CONST_PERSISTENT);

	REGISTER_LONG_CONSTANT("MYSQL_CLIENT_COMPRESS",     CLIENT_COMPRESS,     CONST_CS | CONST_PERSISTENT);
	REGISTER_LONG_CONSTANT("MYSQL_CLIENT_SSL",          CLIENT_SSL,          CONST_CS | CONST_PERSISTENT);
	REGISTER_LONG_CONSTANT("MYSQL_CLIENT_INTERACTIVE",  CLIENT_INTERACTIVE,  CONST_CS | CONST_PERSISTENT);
	REGISTER_LONG_CONSTANT("MYSQL_CLIENT_IGNORE_SPACE", CLIENT_IGNORE_SPACE, CONST_CS | CONST_PERSISTENT);

	return SUCCESS;
}

PHP_MSHUTDOWN_FUNCTION(mysql40)
{
	UNREGISTER_INI_ENTRIES();
	return SUCCESS;
}

PHP_RINIT_FUNCTION(mysql40)
{
	MYSQL40_G(default_link) = NULL;
	MYSQL40_G(num_links) = 0;
	MYSQL40_G(last_connect_error) = NULL;
	MYSQL40_G(last_connect_errno) = 0;
	zend_hash_init(&MYSQL40_G(open_links), 4, NULL, NULL, 0);
	MYSQL40_G(open_links_active) = 1;
	return SUCCESS;
}

PHP_RSHUTDOWN_FUNCTION(mysql40)
{
	MYSQL40_G(open_links_active) = 0;
	php_mysql40_set_default_link(NULL);
	zend_hash_destroy(&MYSQL40_G(open_links));
	if (MYSQL40_G(last_connect_error)) {
		efree(MYSQL40_G(last_connect_error));
		MYSQL40_G(last_connect_error) = NULL;
	}
	MYSQL40_G(last_connect_errno) = 0;
	return SUCCESS;
}

PHP_MINFO_FUNCTION(mysql40)
{
	php_info_print_table_start();
	php_info_print_table_header(2, "MySQL 4.0 Support (mysql40)", "enabled");
	php_info_print_table_row(2, "Extension Version", PHP_MYSQL40_VERSION);
	php_info_print_table_row(2, "Client API Version", mysql_get_client_info());
	php_info_print_table_row(2, "Default Socket", MYSQL40_G(default_socket) ? MYSQL40_G(default_socket) : "");
	php_info_print_table_end();
	DISPLAY_INI_ENTRIES();
}
/* }}} */

zend_module_entry mysql40_module_entry = {
	STANDARD_MODULE_HEADER,
	"mysql40",
	mysql40_functions,
	PHP_MINIT(mysql40),
	PHP_MSHUTDOWN(mysql40),
	PHP_RINIT(mysql40),
	PHP_RSHUTDOWN(mysql40),
	PHP_MINFO(mysql40),
	PHP_MYSQL40_VERSION,
	PHP_MODULE_GLOBALS(mysql40),
	PHP_GINIT(mysql40),
	NULL,
	NULL,
	STANDARD_MODULE_PROPERTIES_EX
};

#ifdef COMPILE_DL_MYSQL40
#ifdef ZTS
ZEND_TSRMLS_CACHE_DEFINE()
#endif
ZEND_GET_MODULE(mysql40)
#endif

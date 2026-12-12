PHP_ARG_WITH([mysql40],
  [for MySQL 4.0 static libmysqlclient.a support],
  [AS_HELP_STRING([--with-mysql40=DIR],
    [Include MySQL 4.0 support statically linking libmysqlclient.a under DIR (default: /usr/src/php8.4-mysql40/mysql40-client)])],
  [/usr/src/php8.4-mysql40/mysql40-client])

if test "$PHP_MYSQL40" != "no"; then
  if test "$PHP_MYSQL40" = "yes"; then
    SEARCH_PATH="/usr/src/php8.4-mysql40/mysql40-client /opt/mysql40-client /opt/mysql40 /opt/mysql"
  else
    SEARCH_PATH="$PHP_MYSQL40"
  fi

  MYSQL40_DIR=""
  for i in $SEARCH_PATH; do
    if test -r "$i/include/mysql/mysql.h"; then
      MYSQL40_DIR="$i"
      break
    fi
  done

  if test -z "$MYSQL40_DIR"; then
    AC_MSG_ERROR([Cannot find MySQL 4.0 headers (include/mysql/mysql.h) under $SEARCH_PATH])
  fi

  MYSQL40_INC_DIR="$MYSQL40_DIR/include/mysql"
  MYSQL40_STATIC_LIB=""
  for d in "$MYSQL40_DIR/lib/mysql" "$MYSQL40_DIR/lib64/mysql" "$MYSQL40_DIR/lib"; do
    if test -r "$d/libmysqlclient.a"; then
      MYSQL40_STATIC_LIB="$d/libmysqlclient.a"
      break
    fi
  done

  if test -z "$MYSQL40_STATIC_LIB"; then
    AC_MSG_ERROR([Cannot find static libmysqlclient.a under $MYSQL40_DIR/lib/mysql (build MySQL 4.0 with -fPIC --without-openssl --disable-shared --enable-static)])
  fi

  AC_MSG_RESULT([found MySQL 4.0 static client: $MYSQL40_STATIC_LIB (inc: $MYSQL40_INC_DIR)])

  PHP_ADD_INCLUDE([$MYSQL40_INC_DIR])

  dnl Statically link -fPIC libmysqlclient.a inside mysql40.so and hide all internal
  dnl MySQL symbols (-Bsymbolic + --exclude-libs,ALL + version-script) so mysql40.so
  dnl never collides with OS libmariadb / libmysqlclient / OpenSSL 3.
  MYSQL40_SYM_FILE="`cd "$srcdir" && pwd`/mysql40.sym"
  if test -r "$MYSQL40_SYM_FILE"; then
    MYSQL40_SHARED_LIBADD="$MYSQL40_STATIC_LIB -lz -lm -lcrypt -Wl,-Bsymbolic -Wl,--exclude-libs,ALL -Wl,--version-script=$MYSQL40_SYM_FILE"
  else
    MYSQL40_SHARED_LIBADD="$MYSQL40_STATIC_LIB -lz -lm -lcrypt -Wl,-Bsymbolic -Wl,--exclude-libs,ALL"
  fi

  PHP_SUBST([MYSQL40_SHARED_LIBADD])
  PHP_NEW_EXTENSION([mysql40], [mysql40.c], [$ext_shared],, [-Wall -Wno-deprecated-declarations])
fi

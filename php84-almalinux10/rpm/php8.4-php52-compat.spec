%global debug_package %{nil}
Name:           php8.4-php52-compat
Version:        1.0.1
Release:        1%{?dist}
Summary:        PHP 5.2.17 -> AlmaLinux 10 AppStream PHP 8.4 compatibility kit
License:        PHP-3.01
BuildArch:      noarch
Requires:       php8.4-mysql40, php8.4-mbstring
AutoReqProv:    no

%description
Drop-in compatibility layer for running legacy PHP 5.2.17 applications on
AlmaLinux 10 standard AppStream PHP 8.4 with minimal source changes:
- /usr/share/php52-compat/php52_compat.php (auto_prepend_file polyfills:
  ereg*, split*, each, create_function, magic_quotes, session_*, mhash*, mcrypt*)
- /usr/share/php52-compat/pear/ (PHP 8.4-compatible PEAR + PEAR::DB -> mysql40.so)
- /etc/php.d/99-php52-compat.ini (auto_prepend_file, charset & error settings)
- /usr/local/bin/scan_php52_compat.php (legacy syntax scanner & safe auto-fixer)

%install
mkdir -p %{buildroot}/usr/share/php52-compat \
         %{buildroot}/etc/php.d \
         %{buildroot}/usr/local/bin
cp -a /usr/share/php52-compat/php52_compat.php %{buildroot}/usr/share/php52-compat/
cp -a /usr/share/php52-compat/pear %{buildroot}/usr/share/php52-compat/
cp -a /etc/php.d/99-php52-compat.ini %{buildroot}/etc/php.d/99-php52-compat.ini
cp -a /usr/local/bin/scan_php52_compat.php %{buildroot}/usr/local/bin/scan_php52_compat.php

%files
/usr/share/php52-compat
%config(noreplace) /etc/php.d/99-php52-compat.ini
/usr/local/bin/scan_php52_compat.php

%changelog
* Sun Dec 13 2026 Local Maintainer <root@localhost> - 1.0.1-1
- Dispatch DB::connect() via __callStatic so legacy PEAR::DB subclasses overriding non-static connect() work unmodified in PHP 8.4.
- Document required internal_encoding = SJIS + zend.multibyte/script_encoding settings in 99-php52-compat.ini.
- Enhance scan_php52_compat.php (--include-html, =& count(), 0-arg mktime(), unquoted define(), and curly-offset quoting).

* Sat Dec 12 2026 Local Maintainer <root@localhost> - 1.0.0-1
- Initial PHP 5.2.17 compatibility layer, PEAR::DB shim, php.ini config, and legacy syntax scanner for AlmaLinux 10 AppStream PHP 8.4.

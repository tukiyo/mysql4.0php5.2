<?php
header('Content-Type: text/plain; charset=UTF-8');

require_once 'DB.php';

echo "=== Alpine 3.25 All-in-One LAMP Sample ===\n";
echo "Host:   " . php_uname('n') . "\n";
echo "Server: " . (isset($_SERVER['SERVER_SOFTWARE']) ? $_SERVER['SERVER_SOFTWARE'] : 'CLI') . "\n";
echo "Time:   " . date('Y-m-d H:i:s T') . "\n";
echo "PHP:    " . phpversion() . "\n";
echo "PEAR:   " . (class_exists('DB') ? 'DB.php OK' : 'MISSING') . "\n";

$conn = @mysql_connect('localhost:/var/run/mysqld/mysqld.sock', 'root', '');
if ($conn) {
    mysql_select_db('sampledb', $conn);
    $res = mysql_query('SELECT VERSION(), updated_at FROM health WHERE id = 1', $conn);
    $row = $res ? mysql_fetch_row($res) : array('?', '?');
    echo "MySQL:  " . $row[0] . " (Y2106 TIMESTAMP=" . $row[1] . ")\n";
    mysql_close($conn);
} else {
    echo "MySQL:  CONNECT FAILED (" . mysql_error() . ")\n";
}

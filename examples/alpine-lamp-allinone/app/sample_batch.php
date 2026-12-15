<?php
// Sample PHP 5.2 CLI batch executed by crond
$conn = @mysql_connect('localhost:/var/run/mysqld/mysqld.sock', 'root', '');
$ver = 'disconnected';
if ($conn) {
    $res = mysql_query('SELECT VERSION()', $conn);
    if ($res) {
        $row = mysql_fetch_row($res);
        $ver = $row[0];
    }
    mysql_close($conn);
}
echo date('Y-m-d H:i:s') . " [sample_batch] PHP=" . phpversion() . " MySQL=" . $ver . "\n";

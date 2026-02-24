#!/usr/bin/perl
use strict;
use warnings;
use HTTP::Daemon;
use HTTP::Response;
use HTTP::Status;
use File::Basename;
use POSIX qw();

my $port = 3000;
my $root = dirname(__FILE__);
$root =~ s|\\|/|g;   # normalize to forward slashes

my %mime = (
    '.html' => 'text/html; charset=utf-8',
    '.css'  => 'text/css',
    '.js'   => 'application/javascript',
    '.json' => 'application/json',
    '.csv'  => 'text/csv',
    '.png'  => 'image/png',
    '.jpg'  => 'image/jpeg',
    '.ico'  => 'image/x-icon',
);

my $d = HTTP::Daemon->new(
    LocalAddr => '127.0.0.1',
    LocalPort => $port,
    Reuse     => 1,
) or die "Cannot create server: $!";

print "Serving on http://localhost:$port/\n";
$| = 1;  # flush stdout immediately so the preview tool sees it

while (my $c = $d->accept) {
    while (my $r = $c->get_request) {
        my $path = $r->url->path;
        $path =~ s|^/||;
        $path = 'raleigh_planner.html' if $path eq '';

        # Security: no path traversal
        $path =~ s|\.\./||g;

        my $file = "$root/$path";
        $file =~ s|//|/|g;

        if (-f $file) {
            my ($ext) = ($file =~ /(\.[^.]+)$/);
            my $mime = $mime{lc($ext) // ''} // 'application/octet-stream';

            open my $fh, '<:raw', $file or do {
                $c->send_error(RC_INTERNAL_SERVER_ERROR);
                next;
            };
            local $/;
            my $body = <$fh>;
            close $fh;

            my $res = HTTP::Response->new(200);
            $res->header('Content-Type'   => $mime);
            $res->header('Content-Length' => length($body));
            $res->header('Connection'     => 'close');
            $res->content($body);
            $c->send_response($res);
            last; # close after one request per connection
        } else {
            $c->send_error(RC_NOT_FOUND, "Not found: $path");
        }
    }
    $c->close;
    undef $c;
}

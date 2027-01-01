package Literature::DisplayOrder;

use strict;
use warnings;
use feature 'fc';
use Exporter 'import';
use Unicode::Normalize 'NFD';

our @EXPORT_OK = qw(
  alphabetical_key by_name by_title by_publication by_release
  cast_by_character roles_by_release
);

sub alphabetical_key {
  my ($text) = @_;
  my $key = fc(NFD($text));
  $key =~ s/\pM//g;
  return $key;
}

sub by_name {
  return sort {
    alphabetical_key($a->name) cmp alphabetical_key($b->name)
      || $a->slug cmp $b->slug
  } @_;
}

sub _compare_titles {
  my ($left, $right) = @_;
  return alphabetical_key($left->title) cmp alphabetical_key($right->title)
    || $left->slug cmp $right->slug;
}

sub by_title {
  return sort { _compare_titles($a, $b) } @_;
}

sub by_publication {
  return sort {
    ($a->get_column('published') || '9999') cmp ($b->get_column('published') || '9999')
      || _compare_titles($a, $b)
  } @_;
}

sub _release_key {
  my ($production) = @_;
  return $production->get_column('release_date')
    || ($production->year ? sprintf('%04d-99-99', $production->year) : '9999');
}

sub _compare_releases {
  my ($left, $right) = @_;
  return _release_key($left) cmp _release_key($right) || _compare_titles($left, $right);
}

sub by_release {
  return sort { _compare_releases($a, $b) } @_;
}

sub _compare_cast {
  my ($left, $right) = @_;
  return alphabetical_key($left->character->name) cmp alphabetical_key($right->character->name)
    || alphabetical_key($left->actor->name) cmp alphabetical_key($right->actor->name)
    || $left->character->slug cmp $right->character->slug
    || $left->actor->slug cmp $right->actor->slug;
}

sub cast_by_character {
  return sort { _compare_cast($a, $b) } @_;
}

sub roles_by_release {
  return sort {
    _compare_releases($a->production, $b->production) || _compare_cast($a, $b)
  } @_;
}

1;

package Literature::Role::HasProducts;

use Moose::Role;
use List::Util qw(shuffle uniqstr);

# Each consumer supplies DBIC relationship paths to the product rows.
requires 'product_paths';

sub products {
  my ($self, $count) = @_;
  $count //= 3;
  return [] if $count <= 0;

  my @asins = map { $self->_product_asins(@$_) } $self->product_paths;
  @asins = shuffle uniqstr @asins;
  splice @asins, $count if @asins > $count;
  return \@asins;
}

sub _product_asins {
  my ($self, @relationships) = @_;
  my @rows = ($self);
  for my $relationship (@relationships) {
    @rows = map { $_->$relationship } @rows;
  }
  return map { $_->asin } @rows;
}

1;

package Literature::Role::HasProducts;

use Moose::Role;
use List::Util 'uniqstr';

# Each consumer supplies DBIC relationship paths to the product rows.
requires 'product_paths';

sub products {
  my ($self) = @_;
  my @asins = uniqstr map { $self->_product_asins(@$_) } $self->product_paths;
  return [sort @asins];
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

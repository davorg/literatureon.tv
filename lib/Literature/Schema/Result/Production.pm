use utf8;
package Literature::Schema::Result::Production;

# Created by DBIx::Class::Schema::Loader
# DO NOT MODIFY THE FIRST PART OF THIS FILE

=head1 NAME

Literature::Schema::Result::Production

=cut

use strict;
use warnings;

use Moose;
use MooseX::NonMoose;
use MooseX::MarkAsMethods autoclean => 1;
extends 'DBIx::Class::Core';

=head1 COMPONENTS LOADED

=over 4

=item * L<DBIx::Class::InflateColumn::DateTime>

=item * L<DBIx::Class::TimeStamp>

=back

=cut

__PACKAGE__->load_components("InflateColumn::DateTime", "TimeStamp");

=head1 TABLE: C<production>

=cut

__PACKAGE__->table("production");

=head1 ACCESSORS

=head2 id

  data_type: 'integer'
  is_auto_increment: 1
  is_nullable: 0

=head2 title

  data_type: 'varchar'
  default_value: null
  is_nullable: 1
  size: 255

=head2 work

  data_type: 'integer'
  is_foreign_key: 1
  is_nullable: 0

=head2 year

  data_type: 'year'
  default_value: null
  is_nullable: 1
  size: 4

=head2 made_by

  data_type: 'varchar'
  default_value: null
  is_nullable: 1
  size: 255

=head2 slug

  data_type: 'varchar'
  default_value: null
  is_nullable: 1
  size: 255

=head2 type

  data_type: 'text'
  default_value: null
  is_nullable: 1

=head2 imdb

  data_type: 'char'
  is_nullable: 1
  size: 15

=head2 release_date

  data_type: 'date'
  is_nullable: 1

=head2 format

  data_type: 'text'
  is_nullable: 1

=head2 release_outlet

  data_type: 'text'
  is_nullable: 1

=cut

__PACKAGE__->add_columns(
  "id",
  { data_type => "integer", is_auto_increment => 1, is_nullable => 0 },
  "title",
  {
    data_type => "varchar",
    default_value => \"null",
    is_nullable => 1,
    size => 255,
  },
  "work",
  { data_type => "integer", is_foreign_key => 1, is_nullable => 0 },
  "year",
  { data_type => "year", default_value => \"null", is_nullable => 1, size => 4 },
  "made_by",
  {
    data_type => "varchar",
    default_value => \"null",
    is_nullable => 1,
    size => 255,
  },
  "slug",
  {
    data_type => "varchar",
    default_value => \"null",
    is_nullable => 1,
    size => 255,
  },
  "type",
  { data_type => "text", default_value => \"null", is_nullable => 1 },
  "imdb",
  { data_type => "char", is_nullable => 1, size => 15 },
  "release_date",
  { data_type => "date", is_nullable => 1 },
  "format",
  { data_type => "text", is_nullable => 1 },
  "release_outlet",
  { data_type => "text", is_nullable => 1 },
);

=head1 PRIMARY KEY

=over 4

=item * L</id>

=back

=cut

__PACKAGE__->set_primary_key("id");

=head1 RELATIONS

=head2 actor_roles

Type: has_many

Related object: L<Literature::Schema::Result::ActorRole>

=cut

__PACKAGE__->has_many(
  "actor_roles",
  "Literature::Schema::Result::ActorRole",
  { "foreign.production" => "self.id" },
  { cascade_copy => 0, cascade_delete => 0 },
);

=head2 production_products

Type: has_many

Related object: L<Literature::Schema::Result::ProductionProduct>

=cut

__PACKAGE__->has_many(
  "production_products",
  "Literature::Schema::Result::ProductionProduct",
  { "foreign.production_id" => "self.id" },
  { cascade_copy => 0, cascade_delete => 0 },
);

=head2 work

Type: belongs_to

Related object: L<Literature::Schema::Result::Work>

=cut

__PACKAGE__->belongs_to(
  "work",
  "Literature::Schema::Result::Work",
  { id => "work" },
  { is_deferrable => 0, on_delete => "NO ACTION", on_update => "NO ACTION" },
);


# Created by DBIx::Class::Schema::Loader v0.07053 @ 2027-01-01 13:51:40
# DO NOT MODIFY THIS OR ANYTHING ABOVE! md5sum:cNf8DWWcfLb0lCby2hfwiA

__PACKAGE__->many_to_many( actors => 'actor_roles', 'actor' );

with 'Literature::Role::HasSlug', 'Literature::Role::HasProducts', 'MooX::Role::JSON_LD';

sub slug_cols { return qw[title year]; }

sub json_ld_type {
  return {
    'Film'      => 'Movie',
    'TV Series' => 'TVSeries',
  }->{$_[0]->type // ''} // 'CreativeWork';
}

sub json_ld_fields {
  return [
    { name => 'title' },
    { datePublished => sub { $_[0]->release_date ? $_[0]->release_date->ymd : undef } },
    { sameAs => sub { $_[0]->imdb ? 'https://www.imdb.com/title/' . $_[0]->imdb . '/' : undef } },
    { isBasedOn => sub {
        my $work = $_[0]->work;
        return { '@type' => $work->json_ld_type, name => $work->title };
      } },
    { productionCompany => sub {
        return unless $_[0]->made_by;
        return { '@type' => 'Organization', name => $_[0]->made_by };
      } },
    { actor => sub {
        my %seen;
        my @actors = grep { !$seen{$_->id}++ } $_[0]->actors->all;
        return @actors ? [map { { '@type' => 'Person', name => $_->name } } @actors] : undef;
      } },
  ];
}

sub seo_summary {
  my $self = shift;
  my $title = $self->title;
  $title .= ' (' . $self->year . ')' if defined $self->year;

  my $work = $self->work;
  my @authors = map { $_->name } $work->authors->all;
  my $credit = @authors ? join(' and ', @authors) . "'s " : '';
  my $format = { Film => 'film', TV => 'television' }->{$self->format // ''} // 'screen';
  my $summary = "$title is a $format adaptation of $credit" . $work->title;
  $summary .= ', produced by ' . $self->made_by if $self->made_by;
  return $summary . '.';
}

around title => sub {
  my $orig = shift;
  my $self = shift;

  if (@_) {
    return $self->$orig(@_);
  } else {
    return $self->$orig // $self->work->title;
  }
};

sub release_label {
  my $self = shift;
  return join ' · ', grep { defined && length } ($self->format, $self->release_outlet);
}

sub display_label {
  my $self = shift;
  return join ' · ', grep { defined && length } ($self->year, $self->release_label);
}

sub product_paths {
  return [qw(production_products)], [qw(work work_products)];
}

# You can replace this text with custom code or comments, and it will be preserved on regeneration
__PACKAGE__->meta->make_immutable;
1;

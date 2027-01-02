package Literature::PageMetadata;

use utf8;
use Moo;
use Encode qw(decode encode FB_CROAK LEAVE_SRC);
use HTML::Entities qw(encode_entities);

has [qw(site_url path name summary)] => (is => 'ro', required => 1);
has [qw(section section_name entry entry_image entry_image_alt)] => (is => 'ro');

with 'MooX::Role::SEOTags', 'MooX::Role::JSON_LD';

sub og_site_name { 'Literature on TV' }
sub og_type { 'website' }
sub og_url { $_[0]->site_url . $_[0]->path }
sub og_image { $_[0]->entry_image // $_[0]->site_url . '/images/bookshelf-banner.jpg' }
sub og_image_alt { $_[0]->entry_image_alt // 'Books on a shelf' }

sub og_title {
  my $self = shift;

  return $self->og_site_name if $self->path eq '/';
  return $self->name . ' | ' . $self->og_site_name;
}

# SEOTags 1.2.1 leaves the text of the title element unescaped.
sub title_tag {
  my $self = shift;

  return '<title>' . encode_entities($self->og_title, '<>&') . '</title>';
}

sub og_description {
  my $self = shift;
  my $text = $self->summary;

  # Some older synopses were UTF-8 encoded before being saved to SQLite.
  if ($text =~ /[\x80-\x9f]/) {
    my $decoded = eval { decode('UTF-8', encode('ISO-8859-1', $text, FB_CROAK | LEAVE_SRC), FB_CROAK) };
    $text = $decoded if defined $decoded;
  }

  $text =~ s/\s+/ /g;
  $text =~ s/^ | $//g;
  return $text if length($text) <= 160;

  my $excerpt = substr($text, 0, 159);
  return $1 if $excerpt =~ /\A(.{79,}[.!?])(?:\s|\z)/;

  $excerpt =~ s/ \S*$//;
  return $excerpt . '…';
}

sub json_ld_type {
  my $self = shift;

  return 'WebSite' if $self->path eq '/';
  return 'WebPage' if !$self->section || $self->entry;
  return 'CollectionPage';
}

sub json_ld_fields {
  return [
    'name',
    { '@id' => sub { $_[0]->og_url . ($_[0]->path eq '/' ? '#website' : '#webpage') } },
    { url => 'og_url' },
    { description => 'og_description' },
    { inLanguage => sub { 'en' } },
    { isPartOf => sub { $_[0]->path ne '/' ? { '@id' => $_[0]->site_url . '/#website' } : undef } },
    'breadcrumb',
    { mainEntity => 'main_entity' },
  ];
}

sub breadcrumb {
  my $self = shift;
  return unless $self->section;

  my @items = (
    [$self->og_site_name, $self->site_url . '/'],
    [$self->section_name, $self->site_url . '/' . $self->section . '/'],
  );
  push @items, [$self->name, $self->og_url] if $self->entry;

  my $position = 0;
  return {
    '@type' => 'BreadcrumbList',
    itemListElement => [
      map { { '@type' => 'ListItem', position => ++$position, name => $_->[0], item => $_->[1] } } @items
    ],
  };
}

sub main_entity {
  my $self = shift;
  return unless $self->entry;

  my $entity = $self->entry->json_ld_data;
  delete $entity->{'@context'};
  $entity->{'@id'} = $self->og_url . '#entity';
  $entity->{url} = $self->og_url;
  $entity->{description} = $self->og_description;
  $entity->{image} = $self->entry_image if $self->entry_image;

  return $entity;
}

sub json_ld_for_html {
  my $self = shift;

  $self->json_ld_encoder->ascii(1);
  my $json = $self->json_ld;
  # Keep catalogue text from ending the HTML script element.
  $json =~ s/</\\u003c/g;
  return $json;
}

1;

use strict;
use warnings;

use experimental 'class';

class Literature;

use feature 'say';

use Template;
use File::Copy::Recursive 'dircopy';
use File::Path 'make_path';
use JSON::PP;
use Time::Piece;
use Literature::DisplayOrder qw(
  alphabetical_key by_name by_title by_publication by_release
  cast_by_character roles_by_release
);
use Literature::PageMetadata;
use Literature::Schema;

field %resources = (
  actors      => ['Actor', 'Actors', 'Browse actors and discover their roles across film and television adaptations of literary works.'],
  authors     => ['Author', 'Authors', 'Browse author biographies and find the novels and plays behind film and television adaptations.'],
  characters  => ['Character', 'Characters', 'Find literary characters, the works they appear in, and their actors on film and television.'],
  productions => ['Production', 'Productions', 'Browse films and television series based on literary works, with production details and cast credits.'],
  works       => ['Work', 'Works', 'Explore novels and plays, their synopses and characters, and compare the casts of their screen adaptations.'],
);

field $url = 'https://literatureon.tv';

field $tt = Template->new({
              INCLUDE_PATH => [ qw( in tt_lib ) ],
              OUTPUT_PATH  => 'docs',
              WRAPPER      => 'page.tt',
              ENCODING     => 'UTF-8',
            });

field $vars = {
  url => $url,
  date => localtime->strftime('%Y-%m-%d'),
};

field $schema = Literature::Schema->get_schema;
field %product_asins_by_path;

method run {

  $self->make_index;
  $self->make_information_pages;

  for (keys %resources) {
    $self->process_resource($_);
  }

  $self->make_sitemap;
  $self->write_product_index;

  dircopy('static', 'docs');
}

method make_index {
  my $seo = $self->page_metadata(
    path => '/',
    name => 'Literature on TV',
    summary => 'Explore film and television adaptations of novels and plays. Browse authors, productions, characters and actors, and compare casts across adaptations.',
  );

  my @recent_productions = $schema->resultset('Production')->search(
    { release_date => { '<=' => $vars->{date} } },
    { order_by => { -desc => [qw(release_date id)] }, rows => 3 },
  )->all;

  $tt->process('index.tt', {
    seo => $seo,
    recent_productions => \@recent_productions,
  }, 'index.html', binmode => ':encoding(UTF-8)')
    or die $tt->error;
}

method page_metadata (%fields) {
  return Literature::PageMetadata->new(
    site_url => $url,
    %fields,
  );
}

method make_information_pages {
  my @pages = (
    ['about', 'About', 'Learn what Literature on TV catalogues, how to compare adaptations and how to suggest additions or report corrections.'],
    ['corrections', 'Corrections', 'Report a mistake or suggest a missing adaptation, character or cast credit in the Literature on TV catalogue.'],
  );

  for my $page (@pages) {
    my ($slug, $name, $summary) = @$page;
    my $path = "/$slug/";
    my $seo = $self->page_metadata(path => $path, name => $name, summary => $summary);

    $tt->process("$slug.tt", { seo => $seo }, "$slug/index.html", binmode => ':encoding(UTF-8)')
      or die $tt->error;
    push @{$vars->{information_paths}}, $path;
  }
}

method actor_groups ($actors) {
  my @actors = map {
    [alphabetical_key($_->name), $_];
  } $actors->all;
  return [] unless @actors;

  my %groups;
  for my $entry (sort { $a->[0] cmp $b->[0] || $a->[1]->id <=> $b->[1]->id } @actors) {
    my ($name_key, $actor) = @$entry;
    my ($initial) = $name_key =~ /^\s*([a-z])/;
    my $label = defined $initial ? uc($initial) : 'Other';
    push @{$groups{$label}}, $actor;
  }

  my @letters = ('A' .. 'Z');
  push @letters, 'Other' if $groups{Other};
  return [
    map { { label => $_, anchor => 'actors-' . lc($_), actors => $groups{$_} // [] } } @letters
  ];
}

method process_resource {
    say "Processing $_";
    my $singular = s/s$//r;
    my ($source, $section_name, $summary) = @{$resources{$_}};

    my $rs = $schema->resultset($source)->search_rs({}, { order_by => 'me.id' });

    my %index_vars = (
      $_ => $rs,
      current_section => $_,
      on_section_index => 1,
      seo => $self->page_metadata(
        path => "/$_/",
        name => $section_name,
        summary => $summary,
        section => $_,
        section_name => $section_name,
      ),
    );
    $index_vars{actor_groups} = $self->actor_groups($rs) if $source eq 'Actor';
    if ($source eq 'Author') {
      my @authors = by_name($rs->all);
      $index_vars{authors} = \@authors;
      $index_vars{author_portraits} = [
        grep { -f "static/images$_->{path}" }
        map {
          my $path = $_->image->{path};
          my $thumbnail = $path =~ s/\.png$/-thumb.webp/r;
          {
            name => $_->name,
            path => -f "static/images$thumbnail" ? $thumbnail : $path,
          };
        } @authors
      ];
    }
    $index_vars{characters} = [by_name($rs->all)] if $source eq 'Character';
    $index_vars{works} = [by_title($rs->all)] if $source eq 'Work';
    $index_vars{productions} = [by_release($rs->all)] if $source eq 'Production';

    $tt->process("$_.tt", \%index_vars, "$_/index.html", binmode => ':encoding(UTF-8)')
      or die $tt->error;

    foreach my $obj ($rs->all) {
      my $path = "$_/" . $obj->slug . '/';
      my $name = $obj->can('title') ? $obj->title : $obj->name;
      my %social_image;

      my $tt_vars = {
        $singular => $obj,
        current_section => $_,
      };

      if ($obj->can('products')) {
        my $asins = $obj->products;
        if (@$asins) {
          $product_asins_by_path{"/$path"} = $asins;
          $tt_vars->{has_products} = 1;
        }
      }

      if ($singular eq 'actor' || $singular eq 'character') {
        my $roles = $obj->related_resultset('actor_roles')->search_rs(
          {}, { prefetch => ['character', 'actor', { production => 'work' }] },
        );
        $tt_vars->{roles} = [roles_by_release($roles->all)];
      }

      if ($singular eq 'author' || $singular eq 'character') {
        $tt_vars->{works} = [by_publication($obj->works->all)];
      }

      if ($singular eq 'work') {
        $tt_vars->{characters} = [by_name($obj->characters->all)];
        $tt_vars->{productions} = [by_release($obj->productions->all)];
      }

      if ($singular eq 'production') {
        my $roles = $obj->related_resultset('actor_roles')->search_rs(
          {}, { prefetch => [qw(character actor)] },
        );
        $tt_vars->{cast} = [cast_by_character($roles->all)];
      }

      if ($singular eq 'author') {
        my $image = $obj->image;
        $tt_vars->{image} = $image;
        if (-f 'static/images' . $image->{path}) {
          %social_image = (
            entry_image => "$url/images" . $image->{path},
            entry_image_alt => $image->{alt},
          );
        }
      }
      if ($singular eq 'production' && defined $obj->year) {
        $name .= ' (' . $obj->year . ')';
      }

      $tt_vars->{seo} = $self->page_metadata(
        path => "/$path",
        name => $name,
        summary => $obj->seo_summary,
        section => $_,
        section_name => $section_name,
        entry => $obj,
        %social_image,
      );

      $tt->process("$singular.tt", $tt_vars, "${path}index.html", binmode => ':encoding(UTF-8)')
        or die $tt->error;

      push @{$vars->{$_}}, $obj;
    }
}

method make_sitemap {
  # Hacky McHackface
  $tt->{SERVICE}{WRAPPER} = [];

  $tt->process('sitemap.tt', $vars, 'sitemap.xml', binmode => ':encoding(UTF-8)')
    or die $tt->error;
}

method write_product_index {
  my $directory = 'docs/data';
  my $path = "$directory/products.json";
  make_path($directory);

  open my $file, '>:raw', $path or die "Cannot open $path: $!";
  print {$file} JSON::PP->new->canonical->ascii->encode(\%product_asins_by_path), "\n"
    or die "Cannot write $path: $!";
  close $file or die "Cannot close $path: $!";
}

1;

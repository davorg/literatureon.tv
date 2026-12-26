use strict;
use warnings;

use experimental 'class';

class Literature;

use feature 'say';

use Template;
use File::Copy::Recursive 'dircopy';
use Time::Piece;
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

method run {

  $self->make_index;

  for (keys %resources) {
    $self->process_resource($_);
  }

  $self->make_sitemap;

  dircopy('static', 'docs');
}

method make_index {
  my $seo = $self->page_metadata(
    path => '/',
    name => 'Literature on TV',
    summary => 'Explore film and television adaptations of novels and plays. Browse authors, productions, characters and actors, and compare casts across adaptations.',
  );

  $tt->process('index.tt', { seo => $seo }, 'index.html', binmode => ':encoding(UTF-8)')
    or die $tt->error;
}

method page_metadata (%fields) {
  return Literature::PageMetadata->new(
    site_url => $url,
    %fields,
  );
}

method process_resource {
    say "Processing $_";
    my $singular = s/s$//r;
    my ($source, $section_name, $summary) = @{$resources{$_}};

    my $rs = $schema->resultset($source);

    $tt->process("$_.tt", {
      $_ => $rs,
      current_section => $_,
      seo => $self->page_metadata(
        path => "/$_/",
        name => $section_name,
        summary => $summary,
        section => $_,
        section_name => $section_name,
      ),
    }, "$_/index.html", binmode => ':encoding(UTF-8)')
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
        $tt_vars->{products} = $obj->products(3);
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

1;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mycv/data/portfolio_data.dart';
import 'package:mycv/router/app_router.dart';

import '../tool/generate_seo.dart';

/// Guards the crawler-readable copy of the site (see tool/generate_seo.dart).
void main() {
  String escaped(String text) => text
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');

  group('generated files are up to date with lib/data', () {
    const hint = 'Run: dart run tool/generate_seo.dart';
    final index = File(indexPath).readAsStringSync();

    test('index.html', () {
      expect(renderIndex(index), index, reason: hint);
    });

    test('links/index.html', () {
      expect(
        File(linksPath).readAsStringSync(),
        renderLinksPage(index),
        reason: hint,
      );
    });

    test('llms.txt', () {
      expect(File(llmsPath).readAsStringSync(), renderLlmsTxt(), reason: hint);
    });
  });

  group('the HTML copy says everything the app says', () {
    final html = renderHomeContent();

    test('identity, summary and contact', () {
      final id = Portfolio.identity;
      for (final text in [
        id.displayName,
        id.fullName,
        id.fullTitle,
        id.location,
        Portfolio.summary,
        id.email,
        id.linkedInUrl,
        id.gitHubUrl,
        id.cvPath,
      ]) {
        expect(html, contains(escaped(text)), reason: text);
      }
    });

    test('every role, product, bullet and store link', () {
      for (final role in Portfolio.roles) {
        for (final text in [
          role.title,
          role.company,
          role.period,
          ...role.bullets,
          for (final p in role.products) ...[
            p.name,
            ?p.category,
            ...p.bullets,
            for (final l in p.links) ?l.url,
          ],
        ]) {
          expect(html, contains(escaped(text)), reason: text);
        }
      }
    });

    test('open source, skills, education and certifications', () {
      for (final text in [
        Portfolio.openSource.name,
        Portfolio.openSource.description,
        Portfolio.openSource.pubDevUrl,
        for (final g in Portfolio.skills) ...[
          g.title,
          for (final s in g.skills) s.name,
        ],
        for (final e in Portfolio.education) ...[e.title, e.institution],
        for (final c in Portfolio.certifications) c.name,
        for (final l in Portfolio.languages) l.name,
      ]) {
        expect(html, contains(escaped(text)), reason: text);
      }
    });

    test('text from the data cannot break out of its tag', () {
      expect(html, isNot(contains(Portfolio.identity.logo)));
      expect(RegExp(r'<script|<AA').hasMatch(html), isFalse);
    });
  });

  group('the links page', () {
    final page = renderLinksPage(File(indexPath).readAsStringSync());

    test('has its own title and canonical URL', () {
      expect(page, contains('<title>Links | Ahmed Alaa</title>'));
      expect(
        page,
        contains(
          '<link rel="canonical" '
          'href="${Portfolio.identity.siteUrl}/links/">',
        ),
      );
      // Flutter only fills the base href placeholder in the root index.html.
      expect(page, isNot(contains(r'$FLUTTER_BASE_HREF')));
      expect(page, contains('<base href="/">'));
    });

    test('lists every quick link and phone', () {
      for (final q in Portfolio.quickLinks) {
        expect(page, contains(q.url));
      }
      for (final p in Portfolio.identity.phones) {
        expect(page, contains('tel:${p.e164}'));
      }
    });
  });

  test('meta descriptions fit what search engines accept (25–160)', () {
    final index = File(indexPath).readAsStringSync();
    for (final page in [index, renderLinksPage(index)]) {
      final description = RegExp(
        '<meta name="description" content="([^"]*)">',
      ).firstMatch(page)!.group(1)!;
      expect(
        description.length,
        inInclusiveRange(25, 160),
        reason: description,
      );
    }
  });

  test('every sitemap URL is a file the build will serve', () {
    final site = Portfolio.identity.siteUrl;
    final locs = RegExp(r'<loc>(.*?)</loc>')
        .allMatches(File('web/sitemap.xml').readAsStringSync())
        .map((m) => m.group(1)!);
    expect(locs, isNotEmpty);
    for (final loc in locs) {
      expect(loc, startsWith('$site/'));
      var path = loc.substring(site.length + 1);
      if (path.isEmpty || path.endsWith('/')) path = '${path}index.html';
      expect(File('web/$path').existsSync(), isTrue, reason: loc);
    }
  });

  group('withoutTrailingSlash', () {
    test('strips the slash the static host adds to /links', () {
      expect(withoutTrailingSlash(Uri.parse('/links/')), '/links');
      expect(withoutTrailingSlash(Uri.parse('/links/?a=1')), '/links?a=1');
    });

    test('leaves the root and clean paths alone', () {
      expect(withoutTrailingSlash(Uri.parse('/')), isNull);
      expect(withoutTrailingSlash(Uri.parse('/links')), isNull);
    });
  });
}

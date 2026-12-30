/// Writes the crawler-readable copy of the site.
///
/// Flutter web paints on a canvas, so the page has no text a search engine
/// or an AI crawler can read. This tool renders the same content the app
/// shows (lib/data/portfolio_data.dart) as plain HTML, structured data and
/// an llms.txt, so there is one source of truth for people and for crawlers.
///
/// Run after changing the data:
///
///     dart run tool/generate_seo.dart
///
/// test/seo_static_test.dart fails when the generated files are out of date.
library;

import 'dart:convert';
import 'dart:io';

import 'package:mycv/data/portfolio_data.dart';

const indexPath = 'web/index.html';
const linksPath = 'web/links/index.html';
const llmsPath = 'web/llms.txt';

const _jsonLdStart = '<!-- seo:jsonld:start -->';
const _jsonLdEnd = '<!-- seo:jsonld:end -->';
const _contentStart = '<!-- seo:content:start -->';
const _contentEnd = '<!-- seo:content:end -->';

final _id = Portfolio.identity;
String get _site => '${_id.siteUrl}/';
String get _linksUrl => '${_id.siteUrl}/links/';
String get _cvUrl => '${_id.siteUrl}/${_id.cvPath}';

void main() {
  final index = renderIndex(File(indexPath).readAsStringSync());
  File(indexPath).writeAsStringSync(index);
  File(linksPath)
    ..createSync(recursive: true)
    ..writeAsStringSync(renderLinksPage(index));
  File(llmsPath).writeAsStringSync(renderLlmsTxt());
  stdout.writeln('Updated $indexPath, $linksPath and $llmsPath');
}

// ── index.html ──────────────────────────────────────────────────────────

/// Returns [template] with the generated blocks refreshed.
String renderIndex(String template) {
  var html = _replaceBlock(template, _jsonLdStart, _jsonLdEnd, renderJsonLd());
  html = _replaceBlock(html, _contentStart, _contentEnd, renderHomeContent());
  return html;
}

/// The /links page: the same shell as the home page (so Flutter boots and
/// opens the links route), with its own title, canonical URL and content.
/// It has to be a real file, otherwise GitHub Pages answers 404 for /links
/// and search engines drop the page.
String renderLinksPage(String index) {
  // Same title the app sets for this route (links_page.dart).
  final title = '${Portfolio.copy.links.pageTitle} | ${_id.displayName}';
  final description =
      'Contact links for ${_id.displayName}, ${_id.fullTitle}: LinkedIn, '
      'GitHub, WhatsApp, email and CV.';
  var html = index.replaceAll(r'$FLUTTER_BASE_HREF', '/');
  html = _replaceBlock(html, _contentStart, _contentEnd, renderLinksContent());
  html = html.replaceFirst(
    RegExp('<title>.*?</title>'),
    '<title>${_esc(title)}</title>',
  );
  html = _setAttr(html, 'name="description"', description);
  html = _setAttr(html, 'property="og:title"', title);
  html = _setAttr(html, 'property="og:description"', description);
  html = _setAttr(html, 'property="og:url"', _linksUrl);
  html = _setAttr(html, 'name="twitter:title"', title);
  html = _setAttr(html, 'name="twitter:description"', description);
  html = html.replaceFirst(
    RegExp('<link rel="canonical" href="[^"]*">'),
    '<link rel="canonical" href="$_linksUrl">',
  );
  return html;
}

String _replaceBlock(String html, String start, String end, String body) {
  final from = html.indexOf(start);
  final to = html.indexOf(end);
  if (from < 0 || to < from) {
    throw StateError('Markers $start … $end are missing from $indexPath');
  }
  return '${html.substring(0, from + start.length)}\n$body\n'
      '${html.substring(to)}';
}

/// Sets the `content` of the meta tag identified by [key].
String _setAttr(String html, String key, String value) {
  final tag = RegExp('<meta ${RegExp.escape(key)} content="[^"]*">');
  if (!tag.hasMatch(html)) throw StateError('No <meta $key> in $indexPath');
  return html.replaceFirst(tag, '<meta $key content="${_esc(value)}">');
}

// ── Structured data ─────────────────────────────────────────────────────

String renderJsonLd() {
  final person = {
    '@type': 'Person',
    '@id': '$_site#person',
    'name': _id.fullName,
    'alternateName': _id.displayName,
    'jobTitle': _id.title,
    'description': Portfolio.summary,
    'url': _site,
    'image': '${_site}og-image.jpg',
    'email': 'mailto:${_id.email}',
    'address': {'@type': 'PostalAddress', 'addressCountry': _id.location},
    'worksFor': [
      for (final role in Portfolio.roles)
        if (role.isCurrent) {'@type': 'Organization', 'name': role.company},
    ],
    'alumniOf': [
      for (final e in Portfolio.education)
        {'@type': 'EducationalOrganization', 'name': e.institution},
    ],
    'knowsLanguage': [for (final l in Portfolio.languages) l.name],
    'knowsAbout': [
      for (final group in Portfolio.skills)
        for (final skill in group.skills) skill.name,
    ],
    'sameAs': [_id.linkedInUrl, _id.gitHubUrl, Portfolio.openSource.pubDevUrl],
  };
  final page = {
    '@context': 'https://schema.org',
    '@type': 'ProfilePage',
    'url': _site,
    'name': '${_id.displayName} | ${_id.fullTitle}',
    'mainEntity': person,
  };
  final json = const JsonEncoder.withIndent(
    '  ',
  ).convert(page).replaceAll('</', r'<\/');
  return '  <script type="application/ld+json">\n$json\n  </script>';
}

// ── Static HTML ─────────────────────────────────────────────────────────

String renderHomeContent() {
  final b = StringBuffer()
    ..writeln('  <main id="static-content">')
    ..writeln('    <header>')
    ..writeln('      <h1>${_esc(_id.displayName)}: ${_esc(_id.fullTitle)}</h1>')
    ..writeln('      <p>${_esc(_id.fullName)} · ${_esc(_id.location)}</p>')
    ..writeln('      <p>${_esc(Portfolio.summary)}</p>')
    ..writeln('      <p>')
    ..writeln('        ${_a('mailto:${_id.email}', _id.email)} ·')
    ..writeln('        ${_a(_id.linkedInUrl, 'LinkedIn')} ·')
    ..writeln('        ${_a(_id.gitHubUrl, 'GitHub')} ·')
    ..writeln('        ${_a(_id.cvPath, 'CV (PDF)')} ·')
    ..writeln('        ${_a('links/', 'All links')}')
    ..writeln('      </p>')
    ..writeln('    </header>')
    ..writeln('    <section>')
    ..writeln('      <h2>Experience</h2>');
  for (final role in Portfolio.roles) {
    b
      ..writeln('      <article>')
      ..writeln('        <h3>${_esc(role.title)}, ${_esc(role.company)}</h3>')
      ..writeln(
        '        <p>${_esc(role.period)} · ${_esc(role.location)} · '
        '${_esc(role.employmentLabel)}</p>',
      );
    for (final product in role.products) {
      b.writeln('        <h4>${_esc(_productTitle(product))}</h4>');
      final links = [
        for (final link in product.links)
          link.hasUrl
              ? _a(link.url!, _kindLabel(link.kind))
              : _esc(_kindLabel(link.kind)),
      ];
      if (links.isNotEmpty) b.writeln('        <p>${links.join(' · ')}</p>');
      _writeList(b, product.bullets);
    }
    _writeList(b, role.bullets);
    b.writeln('      </article>');
  }
  final oss = Portfolio.openSource;
  b
    ..writeln('    </section>')
    ..writeln('    <section>')
    ..writeln('      <h2>Open source</h2>')
    ..writeln('      <h3>${_esc(oss.name)}</h3>')
    ..writeln('      <p>${_esc(oss.description)}</p>')
    ..writeln(
      '      <p>${_a(oss.pubDevUrl, 'pub.dev')} · '
      '${_a(oss.githubUrl, 'GitHub')}</p>',
    )
    ..writeln('    </section>')
    ..writeln('    <section>')
    ..writeln('      <h2>Technical skills</h2>');
  for (final group in Portfolio.skills) {
    b
      ..writeln('      <h3>${_esc(group.title)}</h3>')
      ..writeln(
        '      <p>${_esc(group.skills.map((s) => s.name).join(', '))}</p>',
      );
  }
  b
    ..writeln('    </section>')
    ..writeln('    <section>')
    ..writeln('      <h2>Education</h2>');
  for (final e in Portfolio.education) {
    b
      ..writeln('      <h3>${_esc(e.title)}</h3>')
      ..writeln(
        '      <p>${_esc([e.institution, ?e.detail, e.period].join(' · '))}</p>',
      );
    final note = e.note;
    if (note != null) {
      b.writeln('      <p>${_esc(note.label)}: ${_esc(note.text)}</p>');
    }
  }
  b
    ..writeln('    </section>')
    ..writeln('    <section>')
    ..writeln('      <h2>Certifications</h2>');
  _writeList(b, [
    for (final c in Portfolio.certifications) '${c.name}, ${c.issuer}',
  ], indent: 6);
  b
    ..writeln('    </section>')
    ..writeln('    <section>')
    ..writeln('      <h2>Languages</h2>');
  _writeList(b, [
    for (final l in Portfolio.languages) '${l.name} (${l.level})',
  ], indent: 6);
  b
    ..writeln('    </section>')
    ..writeln('    <section>')
    ..writeln('      <h2>Recognition</h2>');
  _writeList(b, [
    for (final r in Portfolio.recognition) '${r.title}, ${r.detail}',
  ], indent: 6);
  b
    ..writeln('    </section>')
    ..write('  </main>');
  return b.toString();
}

String renderLinksContent() {
  final copy = Portfolio.copy.links;
  final items = <String>[
    '${_a(_site, copy.portfolio)}: ${_esc(copy.portfolioSubtitle)}',
    for (final q in Portfolio.quickLinks)
      '${_a(q.url, q.label)}: ${_esc(q.subtitle)}',
    _a('mailto:${_id.email}', _id.email),
    for (final p in _id.phones)
      '${_a('https://wa.me/${p.e164.replaceAll('+', '')}', 'WhatsApp ${p.label}')}'
          ' · ${_a('tel:${p.e164}', p.display)}',
    _a(_cvUrl, 'CV (PDF)'),
  ];
  final b = StringBuffer()
    ..writeln('  <main id="static-content">')
    ..writeln('    <h1>${_esc(_id.displayName)}: ${_esc(_id.fullTitle)}</h1>')
    ..writeln('    <p>${_esc(_id.fullName)} · ${_esc(_id.location)}</p>')
    ..writeln('    <ul>');
  for (final item in items) {
    b.writeln('      <li>$item</li>');
  }
  b
    ..writeln('    </ul>')
    ..write('  </main>');
  return b.toString();
}

void _writeList(StringBuffer b, List<String> items, {int indent = 8}) {
  if (items.isEmpty) return;
  final pad = ' ' * indent;
  b.writeln('$pad<ul>');
  for (final item in items) {
    b.writeln('$pad  <li>${_esc(item)}</li>');
  }
  b.writeln('$pad</ul>');
}

// ── llms.txt ────────────────────────────────────────────────────────────

/// A Markdown summary for AI assistants (https://llmstxt.org).
String renderLlmsTxt() {
  final b = StringBuffer()
    ..writeln('# ${_id.displayName}: ${_id.fullTitle}')
    ..writeln()
    ..writeln('> ${Portfolio.summary}')
    ..writeln()
    ..writeln('- Full name: ${_id.fullName}')
    ..writeln('- Location: ${_id.location}')
    ..writeln('- Email: ${_id.email}')
    ..writeln('- Portfolio: $_site')
    ..writeln('- LinkedIn: ${_id.linkedInUrl}')
    ..writeln('- GitHub: ${_id.gitHubUrl}')
    ..writeln('- CV (PDF): $_cvUrl')
    ..writeln()
    ..writeln('## Experience');
  for (final role in Portfolio.roles) {
    b
      ..writeln()
      ..writeln('### ${role.title}, ${role.company}')
      ..writeln()
      ..writeln('${role.period} · ${role.location} · ${role.employmentLabel}');
    for (final product in role.products) {
      b
        ..writeln()
        ..writeln('**${_productTitle(product)}**');
      final links = [
        for (final link in product.links)
          if (link.hasUrl) '[${_kindLabel(link.kind)}](${link.url})',
      ];
      if (links.isNotEmpty) b.writeln(links.join(' · '));
      if (product.bullets.isNotEmpty) b.writeln();
      for (final bullet in product.bullets) {
        b.writeln('- $bullet');
      }
    }
    if (role.bullets.isNotEmpty) b.writeln();
    for (final bullet in role.bullets) {
      b.writeln('- $bullet');
    }
  }
  final oss = Portfolio.openSource;
  b
    ..writeln()
    ..writeln('## Open source')
    ..writeln()
    ..writeln('- [${oss.name}](${oss.pubDevUrl}): ${oss.description}')
    ..writeln()
    ..writeln('## Technical skills')
    ..writeln();
  for (final group in Portfolio.skills) {
    b.writeln(
      '- ${group.title}: ${group.skills.map((s) => s.name).join(', ')}',
    );
  }
  b
    ..writeln()
    ..writeln('## Education')
    ..writeln();
  for (final e in Portfolio.education) {
    b.writeln('- ${[e.title, e.institution, ?e.detail, e.period].join(', ')}');
  }
  b
    ..writeln()
    ..writeln('## Certifications')
    ..writeln();
  for (final c in Portfolio.certifications) {
    b.writeln('- ${c.name}, ${c.issuer}');
  }
  b
    ..writeln()
    ..writeln('## Languages')
    ..writeln();
  for (final l in Portfolio.languages) {
    b.writeln('- ${l.name} (${l.level})');
  }
  return b.toString();
}

// ── Helpers ─────────────────────────────────────────────────────────────

String _productTitle(Product p) =>
    p.category == null ? p.name : '${p.name} (${p.category})';

String _kindLabel(LinkKind kind) => switch (kind) {
  LinkKind.ios => 'iOS',
  LinkKind.android => 'Android',
  LinkKind.web => 'Web',
  LinkKind.admin => 'Admin',
};

String _a(String href, String label) =>
    '<a href="${_esc(href)}">${_esc(label)}</a>';

String _esc(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

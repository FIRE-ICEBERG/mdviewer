import 'package:flutter_test/flutter_test.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:mdviewer/features/viewer/domain/document_parser.dart';
import 'package:mdviewer/features/viewer/domain/search.dart';

/// Tags of every element in [node]'s subtree, in document order.
Iterable<String> tagsOf(md.Node node) sync* {
  if (node is md.Element) {
    yield node.tag;
    for (final child in node.children ?? const <md.Node>[]) {
      yield* tagsOf(child);
    }
  }
}

/// Text of every element with [tag] in [node]'s subtree.
Iterable<String> textsOf(md.Node node, String tag) sync* {
  if (node is md.Element) {
    if (node.tag == tag) yield node.textContent;
    for (final child in node.children ?? const <md.Node>[]) {
      yield* textsOf(child, tag);
    }
  }
}

void main() {
  searchStateTests();

  group('findMatches', () {
    List<SearchMatch> search(String markdown, String query) =>
        findMatches(parseMarkdown(markdown).blocks, query);

    test('matches across a soft wrap with an indented next line', () {
      // Rendered as "alpha beta gamma".
      expect(search('alpha beta\n   gamma\n', 'beta gamma'), hasLength(1));
      expect(search('- alpha beta\n  gamma\n', 'beta gamma'), hasLength(1));
    });

    test('code blocks keep their line breaks and indentation', () {
      final block = parseMarkdown('```\nalpha\n   beta\n```\n').blocks.single;

      expect(block.node.textContent, 'alpha\n   beta\n');
    });

    test('finds every occurrence in document order', () {
      final matches = search('cat and cat\n\ndog\n\ncat\n', 'cat');

      expect(matches.map((m) => (m.blockIndex, m.start)), [
        (0, 0),
        (0, 8),
        (2, 0),
      ]);
      expect(matches.every((m) => m.end - m.start == 3), isTrue);
    });

    test('ignores case', () {
      expect(search('Hello HELLO hello\n', 'hELLo'), hasLength(3));
    });

    test('matches across inline formatting', () {
      final matches = search('foo **bar** baz\n', 'foo bar baz');

      expect(matches, hasLength(1));
      expect(matches.single.start, 0);
    });

    test('matches text inside code blocks and tables', () {
      expect(search('```dart\nvoid main() {}\n```\n', 'main'), hasLength(1));
      expect(search('| a | b |\n|---|---|\n| x | needle |\n', 'needle'), [
        isA<SearchMatch>(),
      ]);
    });

    test('treats a soft line break as a space', () {
      expect(search('first line\nsecond line\n', 'line second'), hasLength(1));
    });

    test('does not match across list items or table cells', () {
      expect(search('- one\n- two\n', 'onetwo'), isEmpty);
      expect(search('- one\n- two\n', 'one two'), isEmpty);
      expect(search('| a | b |\n|---|---|\n| x | y |\n', 'x y'), isEmpty);
    });

    test('does not match across blocks', () {
      expect(search('one\n\ntwo\n', 'one two'), isEmpty);
    });

    test('an empty or blank query matches nothing', () {
      expect(search('text\n', ''), isEmpty);
      expect(search('a b\n', '   '), isEmpty);
    });

    test('surrounding whitespace in the query is ignored', () {
      expect(search('needle\n', '  needle '), hasLength(1));
    });

    test('matches do not overlap', () {
      expect(search('aaaa\n', 'aa'), hasLength(2));
    });
  });

  group('highlightNode', () {
    md.Node highlighted(String markdown, String query, {int current = -1}) {
      final blocks = parseMarkdown(markdown).blocks;
      final matches = findMatches(blocks, query);
      return highlightNode(
        blocks.first.node,
        matches,
        current: current < 0 ? null : matches[current],
      );
    }

    test('wraps each match in a mark element', () {
      final node = highlighted('cat and cat\n', 'cat');

      expect(textsOf(node, 'mark'), ['cat', 'cat']);
      expect(node.textContent, 'cat and cat');
    });

    test('keeps the original casing of the text', () {
      final node = highlighted('Hello World\n', 'hello');

      expect(textsOf(node, 'mark'), ['Hello']);
    });

    test('splits a match that spans inline formatting', () {
      final node = highlighted('foo **bar** baz\n', 'oo bar b');

      expect(textsOf(node, 'mark'), ['oo ', 'bar', ' b']);
      expect(tagsOf(node), containsAllInOrder(['p', 'mark', 'strong', 'mark']));
      expect(node.textContent, 'foo bar baz');
    });

    test('marks the current match with its own element', () {
      final node = highlighted('cat and cat\n', 'cat', current: 1);

      expect(textsOf(node, 'mark'), ['cat']);
      expect(textsOf(node, 'mark-current'), ['cat']);
      expect(tagsOf(node).toList(), ['p', 'mark', 'mark-current']);
    });

    test('marks matches in later list items at the right offsets', () {
      final node = highlighted('- alpha\n- beta gamma\n- gamma\n', 'gamma');

      expect(textsOf(node, 'mark'), ['gamma', 'gamma']);
      expect(textsOf(node, 'li').toList()[1], 'beta gamma');
    });

    test('keeps element attributes', () {
      final node = highlighted('[safe link](https://example.com)\n', 'safe');
      final link = (node as md.Element).children!.single as md.Element;

      expect(link.tag, 'a');
      expect(link.attributes['href'], 'https://example.com');
      expect(textsOf(link, 'mark'), ['safe']);
    });

    test('leaves the original tree untouched', () {
      final blocks = parseMarkdown('cat and cat\n').blocks;
      final original = blocks.first.node;

      final copy = highlightNode(original, findMatches(blocks, 'cat'));

      expect(copy, isNot(same(original)));
      expect(tagsOf(original), ['p']);
    });

    test('marks code inside a fenced block', () {
      final node = highlighted('```dart\nvoid main() {}\n```\n', 'main');

      expect(tagsOf(node), ['pre', 'code', 'mark']);
      expect(textsOf(node, 'mark'), ['main']);
      expect(node.textContent, 'void main() {}\n');
    });
  });
}

void searchStateTests() {
  group('SearchState', () {
    SearchState stateFor(String markdown, String query, {int current = 0}) {
      final matches = findMatches(parseMarkdown(markdown).blocks, query);
      return SearchState(query: query, matches: matches, currentIndex: current);
    }

    test('empty state has no current match', () {
      expect(SearchState.empty.current, isNull);
      expect(SearchState.empty.highlightsFor(0), isNull);
    });

    test('groups matches by block', () {
      final state = stateFor('cat and cat\n\ndog\n\ncat\n', 'cat');

      expect(state.highlightsFor(0)!.matches, hasLength(2));
      expect(state.highlightsFor(1), isNull);
      expect(state.highlightsFor(2)!.matches, hasLength(1));
    });

    test('reports the current match only for its own block', () {
      final state = stateFor('cat and cat\n\ndog\n\ncat\n', 'cat', current: 2);

      expect(state.current, state.matches[2]);
      expect(state.highlightsFor(0)!.current, isNull);
      expect(state.highlightsFor(2)!.current, state.matches[2]);
    });

    test('moving the current match leaves other blocks equal', () {
      final state = stateFor('cat and cat\n\ncat\n\ncat\n', 'cat');
      final moved = state.withCurrent(3);

      // Block 1 has a match but is not involved in the move, so a provider
      // `select` on it must see an equal value and skip the rebuild.
      expect(moved.highlightsFor(1), state.highlightsFor(1));
      expect(moved.highlightsFor(0), isNot(state.highlightsFor(0)));
      expect(moved.highlightsFor(2), isNot(state.highlightsFor(2)));
    });
  });
}

/// Sample documents shown in the store screenshots, per locale.
typedef ScreenshotDocs = ({
  List<({String name, String content})> files,
  String tocTarget,
  String searchTerm,
});

const screenshotDocuments = <String, ScreenshotDocs>{
  'en': (
    files: [
      (name: 'Team Handbook.md', content: _enHandbook),
      (name: 'Meeting notes.md', content: _enMeeting),
      (name: 'Reading list.md', content: _enReading),
      (name: 'Article.html', content: '<h1>Saved article</h1><p>Text</p>'),
      (name: 'Ideas.txt', content: 'Ideas\n\nA quiet reader app.\n'),
    ],
    tocTarget: 'Releasing',
    searchTerm: 'release',
  ),
  'ko': (
    files: [
      (name: '팀 핸드북.md', content: _koHandbook),
      (name: '주간 회의록.md', content: _koMeeting),
      (name: '읽을 책.md', content: _koReading),
      (name: '저장한 글.html', content: '<h1>저장한 글</h1><p>본문</p>'),
      (name: '아이디어.txt', content: '아이디어\n\n조용한 읽기 앱.\n'),
    ],
    tocTarget: '배포하기',
    searchTerm: '배포',
  ),
};

const _enHandbook = '''
# Team Handbook

Everything a new teammate needs in the first week. Keep it short, keep it **current**, and link out for the details.

## Weekly rhythm

| Day | What | Where |
| --- | --- | --- |
| Mon | Planning | Room 3 |
| Wed | Design review | Online |
| Fri | Demo & retro | Lounge |

## First week checklist

- [x] Get your laptop and accounts
- [x] Read the architecture notes
- [ ] Pair on a small fix
- [ ] Ship your first release

## Releasing

Every release goes through the same three steps:

```dart
Future<void> release() async {
  await runTests();
  final build = await buildApp();
  await upload(build, track: 'beta');
}
```

> Tip: tag the release before you announce it.

## Who to ask

- Product questions: *Mina*
- Build and release: *Jun*
- Anything else: the team channel
''';

const _koHandbook = '''
# 팀 핸드북

새로 온 동료가 첫 주에 알아야 할 모든 것. 짧게, **최신으로** 유지하고 자세한 내용은 링크로 연결하세요.

## 주간 일정

| 요일 | 내용 | 장소 |
| --- | --- | --- |
| 월 | 주간 계획 | 3번 회의실 |
| 수 | 디자인 리뷰 | 온라인 |
| 금 | 데모와 회고 | 라운지 |

## 첫 주 체크리스트

- [x] 노트북과 계정 받기
- [x] 아키텍처 문서 읽기
- [ ] 작은 버그 함께 고치기
- [ ] 첫 배포 해 보기

## 배포하기

모든 배포는 같은 세 단계를 거칩니다:

```dart
Future<void> release() async {
  await runTests();
  final build = await buildApp();
  await upload(build, track: 'beta');
}
```

> 팁: 배포를 알리기 전에 태그부터 붙이세요.

## 누구에게 물어볼까

- 제품 관련: *민아*
- 빌드와 배포: *준*
- 그 밖의 모든 것: 팀 채널
''';

const _enMeeting = '''
# Weekly sync

## Decisions

- Ship 2.0 on Friday
- Move the demo to the lounge

## Follow-ups

- [ ] Update the release notes
- [ ] Book the room for next week
''';

const _enReading = '''
# Reading list

- [x] The Pragmatic Programmer
- [x] A Philosophy of Software Design
- [ ] Designing Data-Intensive Applications
- [ ] Dune
''';

const _koMeeting = '''
# 주간 회의

## 결정 사항

- 금요일에 2.0 출시
- 데모는 라운지에서

## 할 일

- [ ] 릴리스 노트 정리
- [ ] 다음 주 회의실 예약
''';

const _koReading = '''
# 읽을 책

- [x] 실용주의 프로그래머
- [x] 소프트웨어 설계의 철학
- [ ] 데이터 중심 애플리케이션 설계
- [ ] 듄
''';

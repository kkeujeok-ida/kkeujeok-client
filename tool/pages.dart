// The six sample pages (1100 x 570 pt, landscape).
import 'dart:math' as math;

import 'handwriting.dart';

const red = '#e03131', blue = '#1971c2', green = '#2f9e44';
const orange = '#f76707', brown = '#7f5539', gray = '#495057';
const ink = '#222222', navy = '#1c3d6e', teal = '#0c8599';
const purple = '#9c36b5', yellow = '#f59f00', white = '#ffffff';

typedef Pt = (double, double);

extension Draw on Pg {
  /// A flat colour area (the paint bucket's element).
  void area(List<Pt> pts, String c) => els.add({
    'id': 'f${els.length}',
    'type': 'fill',
    'color': c,
    'tolerance': 0,
    'path': [
      [
        for (final p in pts) [p.$1, p.$2],
      ],
    ],
  });

  List<Pt> ring(double cx, double cy, double rx, double ry, [double a = 0]) => [
    for (var i = 0; i < 40; i++)
      (
        cx +
            rx * math.cos(i * math.pi / 20) * math.cos(a) -
            ry * math.sin(i * math.pi / 20) * math.sin(a),
        cy +
            rx * math.cos(i * math.pi / 20) * math.sin(a) +
            ry * math.sin(i * math.pi / 20) * math.cos(a),
      ),
  ];

  /// Filled and outlined shape.
  void shape(List<Pt> pts, String fill, [String? edge, double w = 1.8]) {
    area(pts, fill);
    if (edge != null) line([...pts, pts.first], c: edge, w: w, wob: .3);
  }

  void disc(double cx, double cy, double r, String fill, [String? edge]) =>
      shape(ring(cx, cy, r, r), fill, edge);

  void card(
    double x,
    double y,
    double w,
    double h,
    String fill, [
    String? edge,
  ]) => shape(
    [
      (x, y + 4),
      (x + 4, y),
      (x + w - 4, y),
      (x + w, y + 4),
      (x + w, y + h - 4),
      (x + w - 4, y + h),
      (x + 4, y + h),
      (x, y + h - 4),
    ],
    fill,
    edge,
  );

  /// A typed text box (the app's text tool, Pretendard).
  void type(
    String t,
    double x,
    double y, {
    double size = 11,
    double width = 200,
    String c = ink,
    bool bold = false,
  }) => els.add({
    'id': 't${els.length}',
    'type': 'text',
    'x': x,
    'y': y,
    'width': width,
    'text': t,
    'size': size,
    'color': c,
    'bold': bold,
    'italic': false,
    'rotation': 0,
    'runs': <Object?>[],
  });

  /// Poster lettering: dark rim, coloured body, thin shine.
  void title(
    String t,
    double x,
    double y,
    double s,
    String body, [
    String rim = ink,
  ]) {
    text(t, x + 2, y + 2, s: s, c: rim, w: s * .19, tool: 'marker');
    text(t, x, y, s: s, c: body, w: s * .11, tool: 'marker');
  }

  void dashed(Pt a, Pt b, [String c = gray]) {
    final n =
        (math.sqrt(math.pow(b.$1 - a.$1, 2) + math.pow(b.$2 - a.$2, 2)) / 9)
            .floor();
    Pt at(double t) => (a.$1 + (b.$1 - a.$1) * t, a.$2 + (b.$2 - a.$2) * t);
    for (var i = 0; i < n; i++) {
      line([at(i / n), at((i + .55) / n)], c: c, w: 1.2, wob: 0);
    }
  }

  void pill(
    String t,
    double x,
    double y,
    String fill,
    String c, {
    double s = 14,
  }) {
    final w = t.runes.fold<double>(
      0,
      (a, r) => a + (r >= 0xAC00 ? s * 1.08 : s * .6),
    );
    card(x, y, w + 16, s + 12, fill, c);
    text(t, x + 9, y + 6, s: s, c: c);
  }

  /// A little round face; [sad] turns the mouth down.
  void face(double x, double y, double r, String fill, {bool sad = false}) {
    disc(x, y, r, fill, ink);
    disc(x - r * .36, y - r * .2, r * .12, ink);
    disc(x + r * .36, y - r * .2, r * .12, ink);
    line(
      [
        (x - r * .42, y + r * (sad ? .55 : .3)),
        (x, y + r * (sad ? .3 : .62)),
        (x + r * .42, y + r * (sad ? .55 : .3)),
      ],
      smooth: true,
      w: 1.3,
    );
  }
}

// ---- lecture 1: photosynthesis poster
Pg lecture1() {
  final p = Pg('01-lecture-biology', 'dot-s', 'cream', 11);
  p.title('광합성', 26, 18, 46, '#40c057', '#1b5e20');
  p.text('빛을 양분으로!', 190, 38, s: 19, c: orange);
  p.under(190, 320, 62, orange);
  p.type(
    '생명과학 3주차 · 식물의 에너지 만들기\n엽록체에서 일어나는 두 단계를 한 장에 정리',
    30,
    76,
    width: 300,
    c: gray,
  );

  // chloroplast
  p.shape(p.ring(500, 235, 218, 128, -.08), '#8ce99a', '#1b5e20', 4);
  p.shape(p.ring(500, 235, 202, 113, -.08), '#d3f9d8', green, 2);
  for (final (x, y, n) in [
    (372.0, 214.0, 5),
    (444.0, 176.0, 6),
    (520.0, 238.0, 5),
    (592.0, 190.0, 6),
    (430.0, 282.0, 3),
    (610.0, 266.0, 3),
  ]) {
    for (var i = 0; i < n; i++) {
      p.shape(
        p.ring(x, y + i * 11, 30, 7),
        i.isEven ? '#40c057' : '#69db7c',
        '#1b5e20',
        1.1,
      );
    }
  }
  p.line([(402, 232), (444, 205)], c: green, w: 3);
  p.line([(472, 208), (520, 260)], c: green, w: 3);
  p.line([(548, 260), (592, 224)], c: green, w: 3);
  p.pill('그라나', 330, 112, '#fff3a6', '#1b5e20');
  p.arrow(372, 140, 390, 200);
  p.pill('스트로마', 566, 100, '#fff3a6', '#1b5e20');
  p.arrow(590, 128, 556, 168);
  p.pill('틸라코이드', 520, 340, '#fff3a6', '#1b5e20');
  p.arrow(540, 338, 522, 300);

  // sun and inputs
  p.disc(260, 150, 22, '#ffd43b', orange);
  for (var i = 0; i < 12; i++) {
    final a = i * math.pi / 6;
    p.line(
      [
        (260 + 28 * math.cos(a), 150 + 28 * math.sin(a)),
        (260 + 40 * math.cos(a), 150 + 40 * math.sin(a)),
      ],
      c: orange,
      w: 2.4,
    );
  }
  p.line(
    [(296, 172), (318, 176), (314, 190), (338, 194), (336, 208)],
    c: yellow,
    w: 3,
  );
  p.arrow(332, 200, 342, 216, c: yellow);
  for (final (x, y) in [(234.0, 232.0), (252.0, 264.0), (222.0, 288.0)]) {
    p.disc(x, y, 11, '#74c0fc', blue);
    p.type('H₂O', x - 8, y - 6, size: 8, width: 30, bold: true);
  }
  p.arrow(268, 258, 304, 250, c: blue);
  p.text('물', 192, 252, s: 18, c: blue);
  for (final (x, y) in [(748.0, 190.0), (770.0, 222.0), (742.0, 252.0)]) {
    p.disc(x, y, 12, '#ced4da', gray);
    p.type('CO₂', x - 9, y - 6, size: 8, width: 30, bold: true);
  }
  p.arrow(728, 226, 704, 232);
  p.text('이산화', 722, 272, s: 14, c: gray);
  p.text('탄소', 722, 292, s: 14, c: gray);

  // left column
  p.card(22, 122, 160, 190, '#e7f5ff', blue);
  p.hl(32, 96, 150, '#74c0fc', 10);
  p.text('명반응', 34, 134, s: 19, c: blue);
  p.type(
    '장소: 틸라코이드 막\n빛 에너지를 흡수해\n물을 분해한다.\n\n· 산소(O₂) 방출\n· ATP 생성\n· NADPH 생성\n빛이 있어야 진행',
    34,
    166,
    width: 140,
  );
  p.card(22, 322, 160, 108, '#fff0f6', '#d6336c');
  p.text('색소', 34, 332, s: 17, c: '#d6336c');
  for (final (i, c) in ['#2b8a3e', '#82c91e', '#fab005', '#f76707'].indexed) {
    p.disc(40, 366 + i * 16.1, 5, c, ink);
  }
  p.type('엽록소 a\n엽록소 b\n카로틴\n잔토필', 54, 358, size: 11.5, width: 100);

  // right: calvin cycle
  p.text('캘빈 회로', 872, 22, s: 21, c: purple);
  p.under(872, 976, 50, purple);
  const cx = 942.0, cy = 158.0, r = 78.0;
  for (var i = 0; i < 3; i++) {
    final a0 = -math.pi / 2 + i * math.pi * 2 / 3;
    final pts = [
      for (var k = 2; k <= 16; k++)
        (cx + r * math.cos(a0 + k * .116), cy + r * math.sin(a0 + k * .116)),
    ];
    final c = [purple, teal, orange][i];
    p.line(pts, c: c, w: 6, smooth: true, tool: 'marker');
    final e = pts.last, a = a0 + 16 * .116 + math.pi / 2;
    p.area([
      (e.$1 + 13 * math.cos(a), e.$2 + 13 * math.sin(a)),
      (e.$1 + 9 * math.cos(a + 2.2), e.$2 + 9 * math.sin(a + 2.2)),
      (e.$1 + 9 * math.cos(a - 2.2), e.$2 + 9 * math.sin(a - 2.2)),
    ], c);
  }
  p.pill('고정', 920, 66, '#f3d9fa', purple);
  p.pill('환원', 1010, 196, '#c5f6fa', teal);
  p.pill('재생', 822, 196, '#ffe8cc', orange);
  p.type('스트로마에서\nCO₂ → 포도당', 906, 145, size: 11, width: 100, bold: true);

  // graph
  p.text('빛의 세기와 광합성량', 808, 252, s: 16);
  p.arrow(830, 420, 1076, 420);
  p.arrow(830, 420, 830, 282);
  p.area([
    (832, 418),
    (870, 368),
    (910, 334),
    (950, 318),
    (1060, 314),
    (1060, 418),
  ], '#e6fcf5');
  p.line(
    [(832, 418), (870, 368), (910, 334), (950, 318), (1000, 314), (1060, 314)],
    c: teal,
    w: 3,
    smooth: true,
  );
  p.dashed((950, 318), (950, 418), red);
  p.text('광포화점', 920, 428, s: 12, c: red);
  p.text('빛', 1062, 428, s: 13);

  // equation banner
  p.card(200, 382, 590, 70, '#fff3bf', orange);
  p.text('6CO_2 + 12H_2O → C_6H_1_2O_6 + 6O_2 + 6H_2O', 216, 408, s: 19);
  p.text('암기!', 722, 354, s: 18, c: red);
  p.oval(745, 363, 32, 17, c: red);

  // comparison table
  p.card(22, 466, 768, 92, white, ink);
  p.area([(24, 468), (788, 468), (788, 489), (24, 489)], '#d3f9d8');
  for (final y in [490.0, 524.0]) {
    p.line([(22, y), (790, y)], w: 1, wob: .2);
  }
  for (final x in [150.0, 470.0]) {
    p.line([(x, 466), (x, 558)], w: 1, wob: .2);
  }
  p.type('구분', 66, 470, size: 12, bold: true, width: 60);
  p.type('명반응', 286, 470, size: 12, bold: true, width: 80);
  p.type('암반응 (캘빈 회로)', 576, 470, size: 12, bold: true, width: 160);
  p.type('필요한 것', 50, 498, size: 12, width: 90, bold: true);
  p.type('만드는 것', 50, 533, size: 12, width: 90, bold: true);
  p.type('빛, 물, ADP, NADP⁺', 162, 498, size: 12, width: 300);
  p.type('O₂, ATP, NADPH', 162, 533, size: 12, width: 300);
  p.type('CO₂, ATP, NADPH', 482, 498, size: 12, width: 300);
  p.type('포도당, ADP, NADP⁺', 482, 533, size: 12, width: 300);

  p.sticky(924, 452, 154, 106, '#fff3a6', () {
    p.text('시험 범위', 14, 20, s: 17, c: red);
    p.text('두 반응의', 14, 50, s: 14);
    p.text('관계 설명!', 14, 74, s: 14);
  });
  return p;
}

// ---- lecture 2: calculus, black paper
Pg lecture2() {
  final p = Pg('02-lecture-math', 'grid-s', 'black', 12);
  const y = '#ffe066', s = '#74c0fc', k = '#faa2c1', g = '#8ce99a';
  p.title('미분과 적분', 24, 18, 34, y, '#e8590c');
  p.text('수학 2 - 5강 총정리', 280, 32, s: 15, c: s);

  // main graph
  double f(double x) => 250 - 62 * math.sin((x - 60) / 62) - (x - 60) * .12;
  p.area([
    (150, 332),
    for (var x = 150.0; x <= 330; x += 6) (x, f(x)),
    (330, 332),
  ], '#1c4a6e');
  for (var x = 162.0; x < 330; x += 18) {
    p.line([(x, f(x) + 4), (x, 330)], c: s, w: 1, wob: .2);
  }
  p.arrow(30, 332, 470, 332, c: white);
  p.arrow(60, 360, 60, 90, c: white);
  p.line(
    [for (var x = 62.0; x <= 450; x += 14) (x, f(x))],
    c: y,
    w: 3.4,
    smooth: true,
  );
  final hi = 60 + 62 * math.pi / 2, lo = 60 + 62 * math.pi * 1.5;
  for (final (x, c) in [(hi - 7, k), (lo - 8, g)]) {
    p.line([(x - 46, f(x)), (x + 46, f(x))], c: c, w: 2.4);
    p.disc(x, f(x), 5, c);
    p.dashed((x, f(x)), (x, 330), c);
  }
  p.text('극댓값', 128, 150, s: 15, c: k);
  p.text('극솟값', 330, 308, s: 15, c: g);
  p.text("f'(x) = 0", 112, 100, s: 17, c: white);
  p.arrow(150, 120, 156, 142, c: white);
  p.text('a', 146, 340, s: 15, c: y);
  p.text('b', 326, 340, s: 15, c: y);
  p.text('x', 474, 322, s: 15, c: white);
  p.text('y', 44, 86, s: 15, c: white);
  p.text('넓이 S', 204, 292, s: 15, c: white);

  // formulas
  p.card(498, 70, 292, 182, '#212529', y);
  p.text('도함수의 정의', 514, 84, s: 17, c: y);
  p.text("f'(x) = ", 514, 138, s: 19, c: white);
  p.text('f(x+h) - f(x)', 598, 116, s: 16, c: white);
  p.line([(598, 146), (776, 144)], c: white, w: 1.8);
  p.text('h', 678, 158, s: 16, c: white);
  p.text('h → 0 극한', 604, 188, s: 13, c: k);
  p.text("(x^n)' = nx^n^-^1", 540, 218, s: 19, c: g);

  p.card(806, 18, 272, 234, '#212529', s);
  p.text('미분 공식표', 822, 32, s: 17, c: s);
  for (final (i, t) in [
    '상수 c → 0',
    'x → 1',
    'x² → 2x',
    'x³ → 3x²',
    'sin x → cos x',
    'cos x → −sin x',
    'eˣ → eˣ',
    'ln x → 1/x',
  ].indexed) {
    p.disc(826, 69.0 + i * 22, 2.5, y);
    p.type(t, 838, 60.0 + i * 22, size: 13, width: 220, c: white);
  }

  // sign table
  p.text('증감표', 26, 372, s: 17, c: k);
  for (var i = 0; i < 4; i++) {
    p.line([(26, 398.0 + i * 34), (470, 398.0 + i * 34)], c: white, w: 1.2);
  }
  for (final x in [26.0, 110.0, 182.0, 254.0, 326.0, 398.0, 470.0]) {
    p.line([(x, 398), (x, 500)], c: white, w: 1.2);
  }
  for (final (r, row) in [
    ['x', '…', '-1', '…', '1', '…'],
    ["f'(x)", '+', '0', '−', '0', '+'],
    ['f(x)', '증가', '2', '감소', '-2', '증가'],
  ].indexed) {
    for (final (c, t) in row.indexed) {
      p.type(
        t,
        52.0 + c * 72 + (c == 0 ? 0 : 10),
        406.0 + r * 34,
        size: 14,
        width: 60,
        c: c == 0 ? s : white,
      );
    }
  }
  p.text('f(x) = x^3 - 3x', 40, 522, s: 19, c: y);
  p.oval(134, 532, 116, 22, c: k);

  // integral
  p.text('정적분', 498, 270, s: 19, c: g);
  p.under(498, 566, 296, g);
  p.line(
    [(532, 316), (522, 314), (518, 326), (516, 366), (510, 378), (500, 374)],
    c: white,
    w: 2.6,
    smooth: true,
  );
  p.text('b', 538, 304, s: 13, c: white);
  p.text('a', 520, 376, s: 13, c: white);
  p.text('f(x) dx = F(b) - F(a)', 548, 338, s: 18, c: white);
  p.card(498, 406, 292, 150, '#212529', g);
  p.text('예제', 512, 418, s: 15, c: g);
  p.type(
    '0부터 2까지 3x² + 2x 를 적분하시오.\n\n[ x³ + x² ] 에 2와 0 대입\n= (8 + 4) − 0',
    512,
    444,
    size: 12.5,
    width: 270,
    c: white,
  );
  p.text('= 12', 676, 524, s: 20, c: y);
  p.oval(704, 532, 46, 19, c: k);

  // volume sketch
  p.text('회전체의 부피', 806, 270, s: 17, c: y);
  p.area([
    (840, 390),
    (880, 350),
    (950, 322),
    (1030, 314),
    (1030, 466),
    (950, 458),
    (880, 430),
  ], '#3b2f5c');
  for (final (x, ry) in [(880.0, 40.0), (950.0, 68.0), (1030.0, 76.0)]) {
    p.oval(x, 390, 16, ry, c: s);
  }
  p.line(
    [(840, 390), (880, 350), (950, 322), (1030, 314)],
    c: y,
    w: 3,
    smooth: true,
  );
  p.line(
    [(840, 390), (880, 430), (950, 458), (1030, 466)],
    c: y,
    w: 3,
    smooth: true,
  );
  p.arrow(820, 390, 1076, 390, c: white);
  p.sticky(900, 474, 174, 86, '#fff3a6', () {
    p.text('V = 단면의', 14, 18, s: 16);
    p.text('넓이를 적분!', 14, 50, s: 16, c: red);
  });
  return p;
}

// ---- meeting 1: weekly sprint board
Pg meeting1() {
  final p = Pg('03-meeting-sprint', 'dot-s', 'white', 13);
  p.hl(24, 270, 46, '#74c0fc', 20);
  p.text('주간 스프린트 회의', 26, 22, s: 26, c: navy);
  p.type(
    '11월 23일 (월) 10:00 · 회의실 B · 참석: 민지, 준호, 서연, 지훈, 하늘',
    28,
    68,
    width: 460,
    c: gray,
  );

  // kanban
  for (final (i, col) in [
    ('할 일', '#fff0f6', '#d6336c'),
    ('진행 중', '#fff9db', orange),
    ('완료', '#ebfbee', green),
  ].indexed) {
    final x = 24.0 + i * 166;
    p.card(x, 96, 154, 300, col.$2, col.$3);
    p.text(col.$1, x + 12, 108, s: 17, c: col.$3);
    final cards = [
      [
        ('설문 결과 정리', '하늘 · 11/27'),
        ('결제 화면 설계', '서연 · 12/01'),
        ('도움말 문구', '지훈 · 12/02'),
      ],
      [
        ('첫 화면 개편', '민지 · 11/26'),
        ('로그인 오류 분석', '준호 · 11/25'),
        ('알림 설정 추가', '준호 · 11/30'),
      ],
      [
        ('시안 B안 확정', '민지 · 완료'),
        ('베타 모집 공지', '지훈 · 완료'),
        ('속도 개선 1차', '서연 · 완료'),
      ],
    ][i];
    for (final (j, c) in cards.indexed) {
      final y = 140.0 + j * 82;
      p.card(x + 9, y, 136, 70, white, '#adb5bd');
      p.area([
        (x + 11, y + 4),
        (x + 17, y + 4),
        (x + 17, y + 66),
        (x + 11, y + 66),
      ], col.$3);
      p.type(c.$1, x + 24, y + 10, size: 12, bold: true, width: 120);
      p.type(c.$2, x + 24, y + 34, size: 10, c: gray, width: 120);
      p.check(x + 124, y + 48, i == 2);
    }
  }
  p.oval(267, 257, 86, 46, c: red, w: 2.4);
  p.text('최우선!', 256, 404, s: 16, c: red);

  // bar chart
  p.card(534, 20, 300, 220, white, navy);
  p.text('주간 활성 사용자', 548, 34, s: 16, c: navy);
  p.line([(556, 206), (818, 206)], w: 1.4);
  for (final (i, h) in [46.0, 62.0, 58.0, 88.0, 104.0, 132.0].indexed) {
    final x = 566.0 + i * 42;
    p.card(x, 206 - h, 26, h, i == 5 ? '#ffa94d' : '#a5d8ff', navy);
    p.type('${i + 1}주', x + 5, 212, size: 10, width: 30, c: gray);
  }
  p.line(
    [(578, 148), (620, 132), (662, 134), (704, 106), (746, 90), (786, 62)],
    c: red,
    w: 2.4,
  );
  p.arrow(776, 69, 798, 52, c: red);
  p.text('+27%', 686, 62, s: 17, c: red);

  // donut
  p.card(850, 20, 228, 220, white, navy);
  p.text('문의 유형', 864, 34, s: 16, c: navy);
  const slices = ['#ff8787', '#ffd43b', '#69db7c', '#74c0fc'];
  var a = -math.pi / 2;
  for (final (i, frac) in [.46, .27, .17, .10].indexed) {
    final n = (frac * 40).ceil();
    final end = a + frac * math.pi * 2;
    p.shape(
      [
        for (var j = 0; j <= n; j++)
          (
            928 + 56 * math.cos(a + (end - a) * j / n),
            138 + 56 * math.sin(a + (end - a) * j / n),
          ),
        for (var j = n; j >= 0; j--)
          (
            928 + 28 * math.cos(a + (end - a) * j / n),
            138 + 28 * math.sin(a + (end - a) * j / n),
          ),
      ],
      slices[i],
      ink,
      1.2,
    );
    a = end;
  }
  for (final (i, t) in ['로그인 46%', '동기화 27%', '내보내기 17%', '기타 10%'].indexed) {
    p.disc(998, 104.0 + i * 24, 5, slices[i]);
    p.type(t, 1008, 97.0 + i * 24, size: 10.5, width: 70);
  }

  // gantt
  p.card(534, 256, 544, 188, white, navy);
  p.text('출시 일정', 548, 268, s: 16, c: navy);
  for (var i = 0; i <= 5; i++) {
    final x = 640.0 + i * 84;
    p.dashed((x, 296), (x, 436), '#adb5bd');
  }
  for (final (i, t) in ['11/23', '11/30', '12/07', '12/14', '12/21'].indexed) {
    p.type(t, 668.0 + i * 84, 280, size: 10, width: 40, c: gray);
  }
  for (final (i, t) in [
    ('기획', 640.0, 130.0, '#b197fc'),
    ('디자인', 690.0, 150.0, '#faa2c1'),
    ('개발', 760.0, 210.0, '#74c0fc'),
    ('검수', 890.0, 110.0, '#ffd43b'),
  ].indexed) {
    final y = 308.0 + i * 32;
    p.type(t.$1, 550, y + 2, size: 12, width: 70, bold: true);
    p.card(t.$2, y, t.$3, 18, t.$4, ink);
  }
  p.shape([(1010, 400), (1019, 410), (1010, 420), (1001, 410)], red, ink);
  p.text('출시!', 1026, 402, s: 14, c: red);

  // decisions
  p.text('결정 사항', 26, 434, s: 18, c: navy);
  p.under(26, 112, 460, navy);
  p.hl(120, 176, 486);
  p.text('1. 출시는 12/14 로 확정', 36, 474, s: 16);
  p.text('2. 로그인 오류를 가장 먼저 해결', 36, 504, s: 16);
  p.text('3. 첫 화면은 시안 B 로 진행', 36, 534, s: 16);
  p.text('다음 회의', 534, 462, s: 17, c: navy);
  p.text('11/30 (월) 10:00', 546, 500, s: 17);
  p.oval(634, 508, 106, 24, c: red);
  p.sticky(776, 456, 146, 102, '#ffc9de', () {
    p.text('위험 요소', 14, 18, s: 16, c: red);
    p.text('검수 기간이', 14, 48, s: 13);
    p.text('빠듯함', 14, 72, s: 13);
  });
  p.sticky(932, 456, 146, 102, '#c5e3ff', () {
    p.text('아이디어', 14, 18, s: 16, c: blue);
    p.text('첫 실행 때', 14, 48, s: 13);
    p.text('안내 3장', 14, 72, s: 13);
  });
  return p;
}

// ---- meeting 2: user journey workshop
Pg meeting2() {
  final p = Pg('04-meeting-journey', 'grid-s', 'cream', 14);
  p.title('사용자 여정 지도', 24, 18, 30, '#9775fa', '#3b1f7a');
  p.type(
    '신제품 기획 워크숍 · 목표: 처음 쓰는 사람도 3분 안에 첫 노트',
    352,
    34,
    width: 460,
    c: gray,
    size: 12,
  );

  const cols = ['#c5e3ff', '#cdf0c4', '#fff3a6', '#ffd8a8', '#ffc9de'];
  const steps = ['발견', '설치', '첫 실행', '첫 노트', '공유'];
  for (var i = 0; i < 5; i++) {
    final x = 112.0 + i * 160;
    p.shape(
      [
        (x, 74),
        (x + 138, 74),
        (x + 156, 92),
        (x + 138, 110),
        (x, 110),
        (x + 16, 92),
      ],
      cols[i],
      navy,
    );
    p.text(steps[i], x + 80 - steps[i].length * 9, 83, s: 17, c: navy);
  }
  for (final (i, t) in ['행동', '생각', '감정'].indexed) {
    p.text(t, 36, [140.0, 214.0, 318.0][i], s: 18, c: navy);
  }
  for (final y in [190.0, 266.0, 392.0]) {
    p.dashed((24, y), (910, y));
  }
  for (final (i, t) in [
    '친구 추천과\n검색으로 알게 됨',
    '스토어에서\n내려받기',
    '권한 안내와\n로그인',
    '펜을 골라\n써 보기',
    '그림 파일로\n보내기',
  ].indexed) {
    p.type(t, 128.0 + i * 160, 130, size: 11.5, width: 150);
  }
  for (final (i, t) in [
    '"필기가\n편할까?"',
    '"용량이\n작네"',
    '"로그인을\n꼭 해야 해?"',
    '"생각보다\n부드럽다"',
    '"예쁘게\n나왔다!"',
  ].indexed) {
    p.card(122.0 + i * 160, 200, 136, 56, cols[i], '#868e96');
    p.type(t, 134.0 + i * 160, 211, size: 12, width: 120, bold: true);
  }

  // emotion curve
  const e = [
    (190.0, 322.0),
    (350.0, 310.0),
    (510.0, 366.0),
    (670.0, 300.0),
    (830.0, 286.0),
  ];
  p.area([(190, 390), ...e, (830, 390)], '#e5dbff');
  p.line(e, c: '#7048e8', w: 3.4, smooth: true);
  for (final (i, q) in e.indexed) {
    p.face(q.$1, q.$2, 14, i == 2 ? '#ff8787' : '#ffe066', sad: i == 2);
  }
  p.oval(510, 364, 40, 28, c: red, w: 2.4);
  p.text('이탈 구간!', 560, 366, s: 16, c: red);

  // matrix
  p.text('개선 우선순위', 26, 404, s: 18, c: navy);
  p.area([(60, 434), (250, 434), (250, 494), (60, 494)], '#d3f9d8');
  p.arrow(60, 554, 450, 554);
  p.arrow(60, 554, 60, 428);
  p.line([(250, 434), (250, 552)], c: gray, w: 1);
  p.line([(62, 494), (444, 494)], c: gray, w: 1);
  p.type('바로 하기\n간편 로그인 · 예시 노트', 72, 446, size: 12, width: 170, bold: true);
  p.type('계획 세우기\n함께 쓰기 · 웹 보기', 262, 446, size: 12, width: 170);
  p.type('나중에\n테마 · 스티커', 72, 506, size: 12, width: 170);
  p.type('보류\n음성 녹음', 262, 506, size: 12, width: 170);
  p.text('효과', 24, 432, s: 11, c: gray);
  p.text('노력', 456, 546, s: 11, c: gray);

  p.text('실행 계획', 496, 404, s: 18, c: navy);
  for (final (i, t) in [
    '로그인 없이 시작하기',
    '예시 노트 3개 넣기',
    '권한 안내 문구 줄이기',
    '12월 2주 시험 출시',
  ].indexed) {
    p.check(500, 440.0 + i * 30, i < 2);
    p.text(t, 526, 440.0 + i * 30, s: 15);
  }

  // persona
  p.card(928, 18, 152, 372, white, navy);
  p.text('대표 사용자', 944, 30, s: 15, c: navy);
  p.face(1004, 108, 46, '#ffe8cc');
  p.area([
    (958, 100),
    (962, 76),
    (984, 60),
    (1018, 58),
    (1044, 76),
    (1050, 100),
    (1030, 82),
    (1000, 90),
    (976, 84),
  ], '#5c3d2e');
  p.type('김하루, 22세\n대학생', 944, 166, size: 12.5, bold: true, width: 130);
  p.type(
    '· 태블릿으로 필기\n· 강의 자료에 메모\n· 예쁜 정리 좋아함\n\n원하는 것\n빠른 시작, 편한 펜\n\n불편한 것\n긴 가입 절차',
    944,
    212,
    size: 11.5,
    width: 134,
  );
  p.sticky(750, 418, 156, 118, '#cdf0c4', () {
    p.text('다음까지', 14, 18, s: 17, c: green);
    p.text('화면 초안', 14, 52, s: 15);
    p.text('2종 준비', 14, 80, s: 15);
  });
  p.sticky(922, 412, 156, 136, '#fff3a6', () {
    p.text('담당', 14, 18, s: 17, c: orange);
    p.text('민지: 화면', 14, 52, s: 14);
    p.text('준호: 개발', 14, 78, s: 14);
    p.text('서연: 문구', 14, 104, s: 14);
  });
  return p;
}

// ---- diary 1: monthly spread
Pg diary1() {
  final p = Pg('05-diary-november', 'plain', 'cream', 15);
  p.title('11월', 28, 16, 42, '#ff922b', '#7f3d0c');
  p.text('가을 기록', 150, 36, s: 19, c: brown);
  p.under(150, 244, 62, orange);

  // calendar
  const x0 = 28.0, y0 = 100.0, cw = 62.0, ch = 52.0;
  for (final (i, d) in ['일', '월', '화', '수', '목', '금', '토'].indexed) {
    p.text(d, x0 + i * cw + 24, 80, s: 13, c: i == 0 ? red : brown);
  }
  const marks = {
    5: '#ffe3e3',
    11: '#fff3bf',
    14: '#d3f9d8',
    21: '#ffd8a8',
    28: '#d0ebff',
  };
  for (var d = 1; d <= 30; d++) {
    final i = d - 1, x = x0 + (i % 7) * cw, y = y0 + (i ~/ 7) * ch;
    p.card(x + 2, y + 2, cw - 4, ch - 4, marks[d] ?? '#fffdf5', '#c9b79c');
    p.type(
      '$d',
      x + 7,
      y + 5,
      size: 10,
      width: 24,
      c: i % 7 == 0 ? red : brown,
    );
  }
  for (final (d, t) in [
    (5, '생일'),
    (11, '시험'),
    (14, '영화'),
    (21, '산책'),
    (28, '바다'),
  ]) {
    final i = d - 1;
    p.text(t, x0 + (i % 7) * cw + 16, y0 + (i ~/ 7) * ch + 24, s: 15);
  }

  // habit tracker
  p.text('습관 기록', 30, 374, s: 17, c: brown);
  const dots = ['#74c0fc', '#8ce99a', '#d0bfff', '#ffc078', '#faa2c1'];
  for (final (r, h) in ['물 마시기', '산책', '독서', '일찍 자기', '일기'].indexed) {
    final y = 404.0 + r * 31;
    p.text(h, 34, y + 2, s: 13);
    for (var i = 0; i < 14; i++) {
      final done = (i * 7 + r * 3) % 5 != 0;
      p.disc(134 + i * 24, y + 9, 9, done ? dots[r] : '#fffdf5', '#c9b79c');
    }
  }

  // landscape picture
  p.card(484, 20, 380, 252, '#d0ebff', brown);
  p.disc(808, 66, 26, '#ffd43b', orange);
  for (final (x, y) in [(540.0, 62.0), (668.0, 48.0)]) {
    for (final (dx, dy, r) in [
      (0.0, 0.0, 16.0),
      (18.0, -8.0, 20.0),
      (38.0, 0.0, 15.0),
    ]) {
      p.disc(x + dx, y + dy, r, white);
    }
  }
  p.area([
    (486, 200),
    (570, 104),
    (650, 190),
    (730, 96),
    (862, 210),
    (862, 268),
    (486, 268),
  ], '#e8a87c');
  p.area([
    (486, 220),
    (560, 168),
    (660, 224),
    (770, 164),
    (862, 232),
    (862, 270),
    (486, 270),
  ], '#c2703d');
  p.area([
    (486, 238),
    (600, 220),
    (720, 244),
    (862, 226),
    (862, 270),
    (486, 270),
  ], '#a9b665');
  p.line(
    [(486, 200), (570, 104), (650, 190), (730, 96), (862, 210)],
    c: brown,
    w: 2.2,
  );
  p.line(
    [(660, 268), (650, 254), (676, 244), (668, 234)],
    c: '#fff3bf',
    w: 9,
    smooth: true,
    tool: 'marker',
  );
  for (final (x, y, c) in [
    (524.0, 222.0, '#fa5252'),
    (556.0, 232.0, '#fab005'),
    (786.0, 220.0, '#f76707'),
    (822.0, 234.0, '#fab005'),
    (748.0, 236.0, '#fa5252'),
  ]) {
    p.line([(x, y + 28), (x, y + 6)], c: brown, w: 3);
    p.shade(x - 17, y - 20, 34, 34, c, pw: 7);
  }
  p.line([(612, 98), (622, 92), (630, 98), (638, 92), (648, 98)], smooth: true);
  p.line([(462, 34), (510, 12)], c: '#ffe066', w: 22, tool: 'highlighter');
  p.line([(842, 12), (884, 40)], c: '#ffe066', w: 22, tool: 'highlighter');

  p.hl(486, 640, 308, '#ffc078', 14);
  p.text('21일, 공원 산책', 488, 290, s: 19, c: brown);
  for (final (i, t) in [
    '노란 은행잎이 길에 가득해서',
    '발밑에서 바스락 소리가 났다.',
    '따뜻한 커피를 마시며',
    '벤치에 한참 앉아 있었다.',
  ].indexed) {
    p.text(t, 490, 326.0 + i * 30, s: 15);
  }
  // coffee
  p.shape([(796, 372), (856, 372), (850, 432), (804, 432)], '#d6a577', brown);
  p.area([(800, 376), (852, 376), (851, 388), (801, 388)], '#6f4518');
  p.line(
    [(855, 386), (872, 390), (870, 410), (852, 416)],
    c: brown,
    w: 2.4,
    smooth: true,
  );
  for (final x in [810.0, 826.0, 842.0]) {
    p.line(
      [(x, 364), (x - 5, 354), (x + 4, 344), (x - 2, 334)],
      c: gray,
      w: 1.3,
      smooth: true,
    );
  }

  // right column
  p.card(890, 20, 190, 152, '#fff9db', orange);
  p.text('이번 달 목표', 904, 32, s: 15, c: orange);
  for (final (i, t) in ['책 두 권 읽기', '매일 만 보 걷기', '일기 쓰기', '요리 배우기'].indexed) {
    p.check(904, 62.0 + i * 27, i != 3);
    p.text(t, 926, 62.0 + i * 27, s: 12);
  }
  // cat
  p.shape([(930, 236), (926, 192), (958, 216)], '#ffc078', brown);
  p.shape([(1008, 216), (1042, 192), (1038, 236)], '#ffc078', brown);
  p.shape(p.ring(984, 256, 62, 52), '#ffc078', brown, 2.2);
  p.area(p.ring(984, 276, 30, 20), '#fff4e6');
  for (final x in [964.0, 1004.0]) {
    p.disc(x, 248, 5, ink);
    p.disc(x - 1.5, 246, 1.6, white);
  }
  p.disc(984, 266, 4, '#f06595');
  p.line(
    [(972, 276), (978, 281), (984, 272), (990, 281), (996, 276)],
    c: brown,
    smooth: true,
  );
  for (final d in [-1.0, 1.0]) {
    for (final dy in [-6.0, 4.0, 14.0]) {
      p.line(
        [(984 + d * 38, 270 + dy / 3), (984 + d * 82, 268 + dy)],
        c: brown,
        w: 1,
      );
    }
  }
  p.text('길에서 만난 친구', 922, 320, s: 13, c: brown);

  p.card(890, 354, 190, 96, white, brown);
  p.text('오늘 기분', 904, 366, s: 14, c: brown);
  for (final (i, c) in [
    '#ff8787',
    '#ffc078',
    '#ffe066',
    '#8ce99a',
    '#74c0fc',
  ].indexed) {
    p.face(915.0 + i * 35, 414, 13, c, sad: i == 0);
  }
  p.oval(1020, 414, 18, 18, c: red, w: 2.4);

  p.sticky(488, 456, 190, 102, '#ffc9de', () {
    p.text('오늘의 행복', 16, 18, s: 17, c: red);
    p.text('바람이 시원했다', 16, 50, s: 14);
    p.text('국수가 맛있었다', 16, 76, s: 14);
  });
  p.sticky(692, 456, 186, 102, '#c5e3ff', () {
    p.text('사고 싶은 것', 16, 18, s: 16, c: blue);
    p.text('새 목도리', 16, 50, s: 14);
    p.text('색연필 세트', 16, 76, s: 14);
  });
  p.text('다음 달도 천천히,', 896, 478, s: 15, c: brown);
  p.text('따뜻하게!', 930, 508, s: 18, c: red);
  p.under(930, 1030, 534);
  return p;
}

// ---- diary 2: travel scrapbook
Pg diary2() {
  final p = Pg('06-diary-travel', 'dot-s', 'white', 16);
  p.title('바다 여행', 26, 16, 44, '#339af0', '#0b3d6e');
  p.text('1박 2일 / 강릉', 296, 36, s: 18, c: teal);

  // main picture
  p.card(26, 92, 452, 300, white, ink);
  p.area([(38, 104), (466, 104), (466, 240), (38, 240)], '#d0ebff');
  p.area([(38, 218), (466, 218), (466, 322), (38, 322)], '#4dabf7');
  p.area([
    (38, 276),
    (150, 262),
    (300, 290),
    (466, 270),
    (466, 336),
    (38, 336),
  ], '#228be6');
  p.area([
    (38, 318),
    (180, 306),
    (330, 330),
    (466, 312),
    (466, 380),
    (38, 380),
  ], '#ffe8b0');
  p.disc(402, 150, 28, '#ff6b6b', red);
  for (final (x, y) in [
    (60.0, 240.0),
    (170.0, 262.0),
    (300.0, 236.0),
    (390.0, 258.0),
    (96.0, 294.0),
    (232.0, 300.0),
    (360.0, 294.0),
  ]) {
    p.line(
      [(x, y), (x + 12, y - 6), (x + 24, y), (x + 36, y - 5)],
      c: white,
      w: 2.4,
      smooth: true,
    );
  }
  p.shape([(176, 226), (280, 226), (262, 252), (194, 252)], '#c92a2a', ink, 2);
  p.line([(226, 226), (226, 130)], w: 2.4);
  p.shape([(232, 134), (284, 214), (232, 214)], '#fff3bf', ink);
  p.shape([(220, 150), (220, 214), (182, 214)], white, ink);
  for (final (x, y) in [(90.0, 140.0), (128.0, 124.0), (322.0, 132.0)]) {
    p.line([
      (x, y),
      (x + 9, y - 7),
      (x + 16, y),
      (x + 23, y - 7),
      (x + 32, y),
    ], smooth: true);
  }
  // parasol and ball
  p.line([(92, 372), (104, 322)], c: brown, w: 3);
  p.shape(
    [(62, 330), (72, 308), (104, 296), (134, 308), (146, 332)],
    '#ff8787',
    ink,
  );
  p.area([(94, 298), (116, 299), (122, 330), (90, 328)], white);
  p.disc(400, 352, 15, '#ffa94d', ink);
  p.line([(386, 352), (414, 352)], c: white, w: 3);
  p.line([(14, 108), (60, 82)], c: '#ffe066', w: 22, tool: 'highlighter');
  p.line([(448, 82), (492, 112)], c: '#ffe066', w: 22, tool: 'highlighter');
  p.hl(34, 306, 456, '#74c0fc');
  for (final (i, t) in [
    '파도 소리를 듣고 있으니',
    '복잡하던 마음이 조용해졌다.',
    '모래에 이름도 쓰고',
    '조개도 두 개 주웠다.',
  ].indexed) {
    p.text(t, 34, 410.0 + i * 33, s: 18);
  }

  // route map
  p.card(498, 20, 330, 258, '#ebfbee', green);
  p.area([
    (740, 22),
    (826, 22),
    (826, 276),
    (768, 276),
    (782, 220),
    (748, 170),
    (770, 112),
    (736, 70),
  ], '#a5d8ff');
  p.text('우리의 길', 512, 32, s: 17, c: green);
  const stops = [(548.0, 230.0), (610.0, 150.0), (692.0, 190.0), (724.0, 92.0)];
  for (var i = 0; i < 3; i++) {
    p.dashed(stops[i], stops[i + 1], red);
  }
  for (final (x, y) in [(536.0, 112.0), (572.0, 98.0), (628.0, 258.0)]) {
    p.shape([(x, y), (x + 22, y - 34), (x + 44, y)], '#69db7c', green);
  }
  for (final (i, q) in stops.indexed) {
    p.shape(
      [
        (q.$1, q.$2),
        (q.$1 - 11, q.$2 - 18),
        (q.$1, q.$2 - 28),
        (q.$1 + 11, q.$2 - 18),
      ],
      red,
      ink,
      1.4,
    );
    p.disc(q.$1, q.$2 - 18, 4, white);
    p.text(
      ['서울', '강릉역', '시장', '안목 해변'][i],
      q.$1 - [20.0, 66.0, 14.0, 70.0][i],
      q.$2 + [6.0, -18.0, 6.0, 8.0][i],
      s: 13,
    );
  }

  // timetable
  p.card(498, 292, 330, 266, white, navy);
  p.text('일정표', 512, 304, s: 17, c: navy);
  p.line([(570, 336), (570, 540)], c: navy, w: 2);
  for (final (i, t) in [
    ('07:10', '기차 출발'),
    ('09:30', '강릉 도착'),
    ('11:00', '중앙 시장 구경'),
    ('13:00', '점심: 초당 순두부'),
    ('15:30', '안목 해변 카페'),
    ('18:00', '노을 보기'),
  ].indexed) {
    final y = 340.0 + i * 36;
    p.disc(
      570,
      y + 8,
      6,
      ['#ff8787', '#ffc078', '#ffe066', '#8ce99a', '#74c0fc', '#d0bfff'][i],
      navy,
    );
    p.type(t.$1, 520, y, size: 12, width: 48, c: gray);
    p.type(t.$2, 586, y - 1, size: 13.5, width: 220, bold: true);
  }

  // expenses
  p.card(846, 20, 234, 190, '#fff9db', orange);
  p.text('여행 경비', 860, 32, s: 17, c: orange);
  p.type('기차표 (왕복)\n숙소\n식사\n카페와 간식\n기념품', 862, 62, size: 12.5, width: 130);
  p.type(
    '55,200\n80,000\n42,000\n18,500\n12,000',
    1004,
    62,
    size: 12.5,
    width: 70,
  );
  p.line([(860, 156), (1066, 154)], w: 1.6);
  p.text('207,700', 960, 172, s: 17, c: red);
  p.oval(1008, 180, 62, 20, c: red);

  // shell, starfish
  p.shape(
    [
      (888, 304),
      for (var i = 0; i <= 10; i++)
        (
          888 + 40 * math.cos(math.pi + i * math.pi / 10),
          304 + (46 + (i.isOdd ? 5 : 0)) * math.sin(math.pi + i * math.pi / 10),
        ),
    ],
    '#ffd8a8',
    orange,
    2,
  );
  for (var i = 1; i < 6; i++) {
    final a = math.pi + i * math.pi / 6;
    p.line(
      [(888, 304), (888 + 36 * math.cos(a), 304 + 42 * math.sin(a))],
      c: orange,
      w: 1.4,
    );
  }
  p.shape(
    [
      for (var i = 0; i < 10; i++)
        (
          1010 + (i.isEven ? 48 : 20) * math.cos(i * math.pi / 5 - 1.57),
          272 + (i.isEven ? 48 : 20) * math.sin(i * math.pi / 5 - 1.57),
        ),
    ],
    '#ff922b',
    brown,
    2,
  );
  for (final (x, y) in [
    (1010.0, 272.0),
    (1010.0, 252.0),
    (996.0, 284.0),
    (1024.0, 284.0),
  ]) {
    p.disc(x, y, 2.5, '#fff3bf');
  }
  p.text('주운 것들', 904, 330, s: 15, c: brown);

  p.sticky(846, 360, 234, 108, '#c5e3ff', () {
    p.text('다음에 또 오면', 16, 18, s: 17, c: blue);
    p.text('서핑 배워 보기', 16, 52, s: 15);
    p.text('일출 꼭 보기', 16, 80, s: 15);
  });
  p.text('기분: 최고!', 862, 492, s: 20, c: red);
  p.line(
    [
      (1040, 538),
      (1012, 514),
      (1016, 496),
      (1030, 494),
      (1040, 506),
      (1050, 494),
      (1064, 496),
      (1068, 514),
      (1040, 538),
    ],
    c: red,
    w: 3,
    smooth: true,
  );
  p.under(862, 980, 524);
  return p;
}

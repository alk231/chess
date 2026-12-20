class PuzzleData {
  const PuzzleData({
    required this.id,
    required this.fen,
    required this.solution,
    required this.title,
    required this.theme,
    this.rating = 1200,
    this.setupMove,
  });

  final String id;
  final String fen;
  final List<String> solution;
  final String title;
  final String theme;
  final int rating;
  final String? setupMove;
}

const _basePuzzleCatalog = <PuzzleData>[
  PuzzleData(
    id: '000001',
    fen: '7k/8/5KQ1/8/8/8/8/8 w - - 0 1',
    solution: ['g6g7'],
    title: 'Mate on g7',
    theme: 'mate in 1',
  ),
  PuzzleData(
    id: '000002',
    fen: 'r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4',
    solution: ['h5f7'],
    title: 'Back-rank mate',
    theme: 'mate in 1',
  ),
  PuzzleData(
    id: '000003',
    fen: '6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1',
    solution: ['d1d8'],
    title: 'Back-rank tactic',
    theme: 'back rank',
  ),
  PuzzleData(
    id: '000004',
    fen: 'r1b1kb1r/pppp1ppp/2n2q2/4p3/2B1P3/5Q2/PPPP1PPP/RNB1K1NR w KQkq - 4 4',
    solution: ['f3f7'],
    title: 'Queen and bishop attack',
    theme: 'fork',
  ),
  PuzzleData(
    id: '000005',
    fen: '5rk1/5ppp/8/8/8/8/5PPP/3RR1K1 w - - 0 1',
    solution: ['e1e8'],
    title: 'Rook infiltration',
    theme: 'back rank',
  ),
  PuzzleData(
    id: '000006',
    fen: 'k7/2Q5/2K5/8/8/8/8/8 w - - 0 1',
    solution: ['c7b7'],
    title: 'Box the king',
    theme: 'mate in 1',
  ),
  PuzzleData(
    id: '000007',
    fen: '7k/6pp/8/8/8/8/5PPP/4R1K1 w - - 0 1',
    solution: ['e1e8'],
    title: 'Cut off escape',
    theme: 'back rank',
  ),
  PuzzleData(
    id: '000008',
    fen: 'r3k2r/pppq1ppp/2np1n2/8/2B1P3/2N2Q2/PPPP1PPP/R1B1K1NR w KQkq - 4 8',
    solution: ['f3f7'],
    title: 'Attack f7',
    theme: 'mate in 1',
  ),
  PuzzleData(
    id: '000009',
    fen: '3q2k1/5ppp/8/8/8/8/5PPP/3QR2K w - - 0 1',
    solution: ['d1d8'],
    title: 'Queen capture',
    theme: 'hanging piece',
  ),
  PuzzleData(
    id: '000010',
    fen: 'r4rk1/ppp2ppp/2n5/8/2B1P3/5Q2/PPPP1PPP/R1B1K1NR w KQkq - 4 8',
    solution: ['f3f7'],
    title: 'Create a mating net',
    theme: 'mate in 2',
  ),
];

const puzzleCatalog = _basePuzzleCatalog;

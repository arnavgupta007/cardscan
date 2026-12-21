import 'package:card_scan/services/card_parser.dart';
import 'package:card_scan/services/ocr_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final parser = CardParser();

  group('CardParser real cards', () {
    test('parses the IIT Roorkee card and ignores the logo as a field', () {
      final parsed = parser.parse(
        _ocrResult([
          'IT ROORKEE',
          'Dr. Sharwan Ram',
          '(Project Fellow, IT Roorkee)',
          'Geospatial Engineering',
          'Indian Institute of Technology Roorkee',
          'Roorkee - 247 667, Uttarakhand State, India',
          'Mobile: +91 9391125740',
          'Email :sharwandidel@gmail.com',
        ]),
      );

      expect(parsed.card.name, 'Dr. Sharwan Ram');
      expect(parsed.card.designation, 'Project Fellow');
      expect(parsed.card.company, 'Indian Institute of Technology Roorkee');
      expect(parsed.card.phone, '+919391125740');
      expect(parsed.card.email, 'sharwandidel@gmail.com');
      expect(parsed.card.website, isEmpty);
      expect(
        parsed.card.address,
        'Roorkee - 247 667, Uttarakhand State, India',
      );
      expect(parsed.card.notes, contains('Geospatial Engineering'));
      expect(parsed.card.name, isNot('IT ROORKEE'));
      expect(parsed.card.company, isNot('IT ROORKEE'));
    });

    test(
      'parses the Prince Enterprises card without inventing a person name',
      () {
        final parsed = parser.parse(
          _ocrResult([
            '9590888855',
            'PRINCE ENTERPRISES',
            'MANUFACTURER OF:',
            'Paper Plates, Raw Materials, Machineries & Etc.',
            'Nimbuwala Gate Inside Jannat Nagar',
            'Ishwar Nagar Road Old Hubli HUBBALLI',
          ]),
        );

        expect(parsed.card.name, isEmpty);
        expect(parsed.confidence['name'], isFalse);
        expect(parsed.card.designation, isEmpty);
        expect(parsed.card.company, 'PRINCE ENTERPRISES');
        expect(parsed.card.phone, '9590888855');
        expect(parsed.card.email, isEmpty);
        expect(parsed.card.website, isEmpty);
        expect(
          parsed.card.address,
          'Nimbuwala Gate Inside Jannat Nagar, Ishwar Nagar Road Old Hubli HUBBALLI',
        );
        expect(
          parsed.card.notes,
          contains('Paper Plates, Raw Materials, Machineries & Etc.'),
        );
      },
    );

    test(
      'parses proprietor card, masked phone, fuzzy company and address prefix',
      () {
        final parsed = parser.parse(
          _ocrResult([
            '86XXXXX56',
            '96XXXXX84',
            'ODASnierprise',
            'Your Satisfation is our Dop Priority',
            'Prop. -',
            'Rounak Das',
            'Manufactarer:',
            'All Kinds of Paper Plates.',
            'Deals in : Paper Plates, All Disposable',
            'Cups & Glasses, Water Bottle etc.',
            '2 Kajli Halt, Jateswr, Alipurduar',
          ]),
        );

        expect(parsed.card.name, 'Rounak Das');
        expect(parsed.card.designation, 'Proprietor');
        expect(parsed.card.company, 'ODASnierprise');
        expect(parsed.confidence['company'], isFalse);
        expect(parsed.card.phone, '86XXXXX56');
        expect(parsed.confidence['phone'], isFalse);
        expect(parsed.card.email, isEmpty);
        expect(parsed.card.website, isEmpty);
        expect(parsed.card.address, 'Kajli Halt, Jateswr, Alipurduar');
        expect(parsed.card.notes, contains('96XXXXX84'));
        expect(
          parsed.card.notes,
          contains('Your Satisfation is our Dop Priority'),
        );
        expect(parsed.card.notes, contains('All Kinds of Paper Plates.'));
        expect(parsed.card.notes, contains('Water Bottle etc.'));
      },
    );
  });

  group('CardParser additional cases', () {
    test('repairs OCR-damaged email forms and keeps the extra in notes', () {
      final parsed = parser.parse(
        _ocrResult(['Email: info @ abc,com', 'name(at)company.com']),
      );

      expect(parsed.card.email, 'info@abc.com');
      expect(parsed.card.notes, contains('name@company.com'));
      expect(parsed.confidence['email'], isTrue);
    });

    test(
      'normalizes Indian mobile and landline formats and keeps extra phones',
      () {
        final parsed = parser.parse(
          _ocrResult([
            '+91-98765 43210',
            '098765 43210',
            'Tel: 0120-4567890',
            'M: 9876543210 / 9123456780',
            'Call: +44 20 7946 0958',
          ]),
        );

        expect(parsed.card.phone, '+919876543210');
        expect(parsed.card.notes, contains('09876543210'));
        expect(parsed.card.notes, contains('01204567890'));
        expect(parsed.card.notes, contains('9876543210'));
        expect(parsed.card.notes, contains('9123456780'));
        expect(parsed.card.notes, contains('+442079460958'));
      },
    );

    test('keeps a website separate from an email domain', () {
      final parsed = parser.parse(
        _ocrResult(['www.example.com', 'Email: person@example.com']),
      );

      expect(parsed.card.website, 'www.example.com');
      expect(parsed.card.email, 'person@example.com');
    });

    test(
      'recognizes a prefixed name, designation and private limited company',
      () {
        final parsed = parser.parse(
          _ocrResult(['Mr. Amit Kumar', 'Sales Manager', 'ABC Pvt. Ltd.']),
        );

        expect(parsed.card.name, 'Mr. Amit Kumar');
        expect(parsed.card.designation, 'Sales Manager');
        expect(parsed.card.company, 'ABC Pvt. Ltd.');
      },
    );

    test('empty and punctuation-only OCR safely returns empty fields', () {
      final empty = parser.parse(const OcrResult(fullText: '', lines: []));
      final garbage = parser.parse(_ocrResult(['!!!', '??? ###']));

      for (final parsed in [empty, garbage]) {
        expect(parsed.card.name, isEmpty);
        expect(parsed.card.designation, isEmpty);
        expect(parsed.card.company, isEmpty);
        expect(parsed.card.phone, isEmpty);
        expect(parsed.card.email, isEmpty);
        expect(parsed.card.website, isEmpty);
        expect(parsed.card.address, isEmpty);
        expect(parsed.card.notes, isEmpty);
        expect(parsed.confidence['name'], isFalse);
        expect(parsed.confidence['company'], isFalse);
      }
    });

    test(
      'parses lines from the back image and preserves their source index',
      () {
        final parsed = parser.parse(
          _ocrResult(
            ['Asha Verma'],
            back: ['Mobile: +91 98765 43210', 'asha@example.in'],
          ),
        );

        expect(parsed.card.name, 'Asha Verma');
        expect(parsed.card.phone, '+919876543210');
        expect(parsed.card.email, 'asha@example.in');
        expect(parsed.card.phone, isNotEmpty);
      },
    );

    test('does not treat a six-digit PIN as a telephone number', () {
      final parsed = parser.parse(_ocrResult(['PIN: 247 667']));

      expect(parsed.card.phone, isEmpty);
      expect(parsed.card.address, 'PIN: 247 667');
    });

    test('corrects O, lowercase l, and S on clearly labeled phone lines', () {
      final parsed = parser.parse(
        _ocrResult(['Mobile: 9S7654321O', 'M: 9l7654321O']),
      );

      expect(parsed.card.phone, '9576543210');
      expect(parsed.card.notes, contains('9176543210'));
    });
  });
}

OcrResult _ocrResult(List<String> front, {List<String> back = const []}) {
  final lines = <OcrLine>[];

  void addSide(List<String> texts, int imageIndex) {
    for (var index = 0; index < texts.length; index++) {
      final text = texts[index];
      lines.add(
        OcrLine(
          text: text,
          top: index * 24.0,
          left: 0,
          width: text.length * 8.0,
          height: 18,
          imageIndex: imageIndex,
          imagePath: imageIndex == 0 ? 'front.jpg' : 'back.jpg',
        ),
      );
    }
  }

  addSide(front, 0);
  addSide(back, 1);
  final allText = [...front, ...back].join('\n');
  return OcrResult(fullText: allText, lines: lines);
}

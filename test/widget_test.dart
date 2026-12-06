import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:p03_kelolakos/data/room_repository.dart';
import 'package:p03_kelolakos/main.dart';

void main() {
  testWidgets('Alur utama: tambah kamar dan ubah status 3x tanpa crash',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final repository = RoomRepository();
    await tester.pumpWidget(KelolaKosApp(repository: repository));

    expect(find.text('KelolaKos'), findsOneWidget);
    expect(find.text('Kamar 101'), findsOneWidget);

    for (var i = 1; i <= 3; i++) {
      // 1. Buka layar Tambah Kamar
      await tester.tap(find.text('Tambah Kamar'));
      await tester.pumpAndSettle();

      // 2. Isi form
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nomor / Nama Kamar *'),
        '30$i',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Harga Sewa per Bulan (Rp) *'),
        '1500000',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Fasilitas Kamar *'),
        'AC, WiFi',
      );

      // 3. Simpan kamar
      await tester.ensureVisible(find.text('Simpan Kamar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan Kamar'));
      await tester.pumpAndSettle();

      // 4. Pastikan kamar muncul di daftar dan buka detail
      final roomTitle = find.text('Kamar 30$i');
      await tester.scrollUntilVisible(
        roomTitle,
        200,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(roomTitle, findsOneWidget);
      await tester.ensureVisible(roomTitle);
      await tester.pumpAndSettle();
      await tester.tap(roomTitle);
      await tester.pumpAndSettle();

      // 5. Ubah status hunian dan kembali
      await tester.ensureVisible(find.text('Tandai Sebagai Terisi (Ditempati)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tandai Sebagai Terisi (Ditempati)'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Kembali ke Daftar Kamar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kembali ke Daftar Kamar'));
      await tester.pumpAndSettle();
    }

    expect(repository.totalCount, 6);
  });

  testWidgets('Validasi form menolak input kosong dan angka tidak valid',
      (WidgetTester tester) async {
    await tester.pumpWidget(KelolaKosApp());
    await tester.tap(find.text('Tambah Kamar'));
    await tester.pumpAndSettle();

    // Submit kosong
    await tester.ensureVisible(find.text('Simpan Kamar'));
    await tester.tap(find.text('Simpan Kamar'));
    await tester.pumpAndSettle();

    expect(find.text('Nomor kamar wajib diisi'), findsOneWidget);
    expect(find.text('Harga sewa tidak boleh kosong'), findsOneWidget);
    expect(find.text('Fasilitas kamar tidak boleh kosong'), findsOneWidget);

    // Input aneh pada harga dan fasilitas
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nomor / Nama Kamar *'),
      'A-99',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Harga Sewa per Bulan (Rp) *'),
      'abc',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Fasilitas Kamar *'),
      ',,,',
    );

    await tester.ensureVisible(find.text('Simpan Kamar'));
    await tester.tap(find.text('Simpan Kamar'));
    await tester.pumpAndSettle();

    expect(
      find.text('Masukkan nominal angka valid lebih dari 0'),
      findsOneWidget,
    );
    expect(
      find.text('Masukkan minimal satu nama fasilitas yang valid'),
      findsOneWidget,
    );
  });

  testWidgets('Responsif di potret, landscape, tablet, dan skala teks 150%',
      (WidgetTester tester) async {
    final sizes = <Size>[
      const Size(360, 800), // Ponsel potret
      const Size(800, 360), // Ponsel landscape
      const Size(1024, 768), // Tablet / jendela lebar
    ];

    for (final size in sizes) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: const TextScaler.linear(1.5),
          ),
          child: KelolaKosApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  });
}

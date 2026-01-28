import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import 'package:credit_flowflutter/models/client_model.dart';
import 'package:credit_flowflutter/models/product_model.dart';
import 'package:credit_flowflutter/models/vendor_model.dart';
import 'package:credit_flowflutter/models/credit_model.dart';
import 'package:credit_flowflutter/models/installment_model.dart';

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  static const _dbName = 'credit_flow.db';

  // ✅ versión por schema (products.type). No la cambies si no cambia el schema.
  static const _dbVersion = 4;

  Database? _db;

  Future<Database> get database async {
    _db ??= await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _dbName);

    return openDatabase(
      path,
      version: _dbVersion,
      onCreate: (db, version) async {
        await _createAll(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        // Para desarrollo: resetea esquema si venías de un schema diferente.
        // Importante: esto borra data. Para producción se haría migración incremental.
        await _dropAll(db);
        await _createAll(db);
      },
    );
  }

  Future<void> _dropAll(Database db) async {
    await db.execute('DROP TABLE IF EXISTS installments');
    await db.execute('DROP TABLE IF EXISTS credits');
    await db.execute('DROP TABLE IF EXISTS vendors');
    await db.execute('DROP TABLE IF EXISTS products');
    await db.execute('DROP TABLE IF EXISTS clients');
  }

  Future<void> _createAll(Database db) async {
    await db.execute('''
      CREATE TABLE clients(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT NOT NULL,
        address TEXT NOT NULL
      )
    ''');

    // ✅ products incluye stock + type
    await db.execute('''
      CREATE TABLE products(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        category TEXT NOT NULL,
        salePrice REAL NOT NULL,
        stock INTEGER NOT NULL DEFAULT 0,
        type TEXT NOT NULL DEFAULT 'physical'
      )
    ''');

    await db.execute('''
      CREATE TABLE vendors(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT NOT NULL,
        commissionPercent REAL NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE credits(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        clientId INTEGER,
        productId INTEGER NOT NULL,
        vendorId INTEGER,
        totalPrice REAL NOT NULL,
        downPayment REAL NOT NULL DEFAULT 0,
        financedAmount REAL NOT NULL DEFAULT 0,
        installmentAmount REAL NOT NULL,
        installmentsCount INTEGER NOT NULL,
        paymentType TEXT NOT NULL,
        vendorCommissionPercent REAL NOT NULL DEFAULT 0,
        vendorCommissionAmount REAL NOT NULL DEFAULT 0,
        startDate TEXT NOT NULL,
        dueDay INTEGER NOT NULL DEFAULT 1,
        status TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE installments(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        creditId INTEGER NOT NULL,
        number INTEGER NOT NULL,
        amount REAL NOT NULL,
        dueDate TEXT NOT NULL,
        status TEXT NOT NULL,
        lateFee REAL NOT NULL DEFAULT 0,
        paidDate TEXT
      )
    ''');
  }

  // -------------------------
  // CLIENTS
  // -------------------------
  Future<List<Client>> getClients() async {
    final db = await database;
    final rows = await db.query('clients', orderBy: 'id DESC');
    return rows.map((e) => Client.fromMap(e)).toList();
  }

  Future<int> insertClient(Client c) async {
    final db = await database;
    return db.insert(
      'clients',
      c.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int> updateClient(Client c) async {
    final db = await database;
    return db.update('clients', c.toMap(), where: 'id = ?', whereArgs: [c.id]);
  }

  Future<void> deleteClient(int id) async {
    final db = await database;
    await db.delete('clients', where: 'id = ?', whereArgs: [id]);
  }

  Future<Client?> getClientById(int id) async {
    final db = await database;
    final rows = await db.query(
      'clients',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Client.fromMap(rows.first);
  }

  // -------------------------
  // PRODUCTS
  // -------------------------
  Future<List<Product>> getProducts() async {
    final db = await database;
    final rows = await db.query('products', orderBy: 'id DESC');
    return rows.map((e) => Product.fromMap(e)).toList();
  }

  Future<int> insertProduct(Product p) async {
    final db = await database;
    return db.insert(
      'products',
      p.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int> updateProduct(Product p) async {
    final db = await database;
    return db.update('products', p.toMap(), where: 'id = ?', whereArgs: [p.id]);
  }

  Future<void> deleteProduct(int id) async {
    final db = await database;
    await db.delete('products', where: 'id = ?', whereArgs: [id]);
  }

  Future<Product?> getProductById(int id) async {
    final db = await database;
    final rows = await db.query(
      'products',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Product.fromMap(rows.first);
  }

  // Ajustar stock (positivo o negativo)
  Future<void> adjustProductStock(int productId, int delta) async {
    final db = await database;
    await db.rawUpdate(
      'UPDATE products SET stock = stock + ? WHERE id = ?',
      [delta, productId],
    );
  }

  // ✅ asegurar “producto” préstamo efectivo (type=cash)
  Future<Product> ensureCashLoanProduct() async {
    final db = await database;

    final rows = await db.query(
      'products',
      where: 'type = ?',
      whereArgs: ['cash'],
      limit: 1,
    );

    if (rows.isNotEmpty) {
      return Product.fromMap(rows.first);
    }

    final id = await db.insert('products', {
      'name': 'Préstamo en efectivo',
      'category': 'Efectivo',
      'salePrice': 0.0,
      'stock': 0,
      'type': 'cash',
    });

    final created = await getProductById(id);
    return created!;
  }

  // validar si un producto ya está usado en créditos
  Future<int> countCreditsByProduct(int productId) async {
    final db = await database;
    final res = await db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM credits WHERE productId = ?',
      [productId],
    );
    return (res.first['cnt'] as int?) ?? 0;
  }

  // -------------------------
  // VENDORS
  // -------------------------
  Future<List<Vendor>> getVendors() async {
    final db = await database;
    final rows = await db.query('vendors', orderBy: 'id DESC');
    return rows.map((e) => Vendor.fromMap(e)).toList();
  }

  Future<int> insertVendor(Vendor v) async {
    final db = await database;
    return db.insert(
      'vendors',
      v.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int> updateVendor(Vendor v) async {
    final db = await database;
    return db.update('vendors', v.toMap(), where: 'id = ?', whereArgs: [v.id]);
  }

  Future<void> deleteVendor(int id) async {
    final db = await database;
    await db.delete('vendors', where: 'id = ?', whereArgs: [id]);
  }

  Future<Vendor?> getVendorById(int id) async {
    final db = await database;
    final rows = await db.query(
      'vendors',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Vendor.fromMap(rows.first);
  }

  // -------------------------
  // CREDITS
  // -------------------------
  Future<List<Credit>> getCredits() async {
    final db = await database;
    final rows = await db.query('credits', orderBy: 'id DESC');
    return rows.map((e) => Credit.fromMap(e)).toList();
  }

  Future<List<Credit>> getCreditsByClient(int clientId) async {
    final db = await database;
    final rows = await db.query(
      'credits',
      where: 'clientId = ?',
      whereArgs: [clientId],
      orderBy: 'id DESC',
    );
    return rows.map((e) => Credit.fromMap(e)).toList();
  }

  Future<List<Credit>> getCreditsByClientId(int clientId) => getCreditsByClient(clientId);

  // ✅ NUEVO: obtener crédito por id (para refrescar status en detalle)
  Future<Credit?> getCreditById(int id) async {
    final db = await database;
    final rows = await db.query(
      'credits',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Credit.fromMap(rows.first);
  }

  Future<int> insertCredit(Credit credit) async {
    final db = await database;
    return db.insert('credits', credit.toMap());
  }

  Future<void> deleteCredit(int creditId) async {
    final db = await database;
    await db.transaction((txn) async {
      final creditRows = await txn.query(
        'credits',
        where: 'id = ?',
        whereArgs: [creditId],
        limit: 1,
      );

      if (creditRows.isNotEmpty) {
        final productId = creditRows.first['productId'] as int;

        // devolver stock solo si el producto es physical
        final prodRows = await txn.query(
          'products',
          columns: ['type'],
          where: 'id = ?',
          whereArgs: [productId],
          limit: 1,
        );

        final type = (prodRows.isNotEmpty ? (prodRows.first['type'] as String?) : null) ?? 'physical';
        final isCash = type == 'cash';

        if (!isCash) {
          await txn.rawUpdate(
            'UPDATE products SET stock = stock + 1 WHERE id = ?',
            [productId],
          );
        }
      }

      await txn.delete('installments', where: 'creditId = ?', whereArgs: [creditId]);
      await txn.delete('credits', where: 'id = ?', whereArgs: [creditId]);
    });
  }

  Future<void> recalcAndUpdateCreditStatus(int creditId) async {
    final db = await database;
    final inst = await getInstallmentsByCredit(creditId);

    if (inst.isEmpty) return;

    final hasMora = inst.any((i) => i.status == 'mora');
    final allPaid = inst.every((i) => i.status == 'pagada');

    final newStatus = allPaid ? 'finalizado' : (hasMora ? 'mora' : 'activo');

    await db.update(
      'credits',
      {'status': newStatus},
      where: 'id = ?',
      whereArgs: [creditId],
    );
  }

  // sumar meses sin romper el día (ej: 31 -> 30/28)
  DateTime _addMonthsClamped(DateTime date, int monthsToAdd) {
    final y = date.year;
    final m = date.month;

    final totalMonths = (y * 12 + (m - 1)) + monthsToAdd;
    final newYear = totalMonths ~/ 12;
    final newMonth = (totalMonths % 12) + 1;

    final lastDayOfNewMonth = DateTime(newYear, newMonth + 1, 0).day;
    final newDay = date.day > lastDayOfNewMonth ? lastDayOfNewMonth : date.day;

    return DateTime(newYear, newMonth, newDay);
  }

  // Inserta el crédito y genera cuotas:
  // semanal (7), quincenal (15), mensual (por meses).
  // ✅ Stock: solo para productos type=physical. (cash no valida/desc.)
  Future<void> insertCreditAndGenerateInstallments(Credit credit) async {
    final db = await database;

    await db.transaction((txn) async {
      final prodRows = await txn.query(
        'products',
        columns: ['id', 'stock', 'type'],
        where: 'id = ?',
        whereArgs: [credit.productId],
        limit: 1,
      );

      if (prodRows.isEmpty) {
        throw Exception('Producto no existe (id=${credit.productId})');
      }

      final type = (prodRows.first['type'] as String?) ?? 'physical';
      final isCash = type == 'cash';

      if (!isCash) {
        final currentStock = (prodRows.first['stock'] as int?) ?? 0;
        if (currentStock <= 0) {
          throw Exception('No hay stock disponible para este producto.');
        }
      }

      final creditId = await txn.insert('credits', credit.toMap());

      if (!isCash) {
        await txn.rawUpdate(
          'UPDATE products SET stock = stock - 1 WHERE id = ?',
          [credit.productId],
        );
      }

      final start = DateTime.parse(credit.startDate);

      for (int n = 1; n <= credit.installmentsCount; n++) {
        DateTime due;

        if (credit.paymentType == 'quincenal') {
          due = start.add(Duration(days: 15 * n));
        } else if (credit.paymentType == 'mensual') {
          due = _addMonthsClamped(start, n);
        } else {
          due = start.add(Duration(days: 7 * n)); // semanal default
        }

        final inst = Installment(
          creditId: creditId,
          number: n,
          amount: credit.installmentAmount,
          dueDate: due.toIso8601String(),
          status: 'pendiente',
          lateFee: 0,
          paidDate: null,
        );

        await txn.insert('installments', inst.toMap());
      }
    });
  }

  // -------------------------
  // INSTALLMENTS
  // -------------------------
  Future<List<Installment>> getInstallmentsByCredit(int creditId) async {
    final db = await database;
    final rows = await db.query(
      'installments',
      where: 'creditId = ?',
      whereArgs: [creditId],
      orderBy: 'number ASC',
    );
    return rows.map((e) => Installment.fromMap(e)).toList();
  }

  Future<List<Installment>> getInstallmentsByCreditId(int creditId) => getInstallmentsByCredit(creditId);

  Future<void> markInstallmentPaid(int installmentId) async {
    final db = await database;
    await db.update(
      'installments',
      {
        'status': 'pagada',
        'paidDate': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [installmentId],
    );

    final instRow = await db.query(
      'installments',
      where: 'id = ?',
      whereArgs: [installmentId],
      limit: 1,
    );

    if (instRow.isNotEmpty) {
      final creditId = instRow.first['creditId'] as int;
      await recalcAndUpdateCreditStatus(creditId);
    }
  }

  Future<void> setInstallmentLateFee(int installmentId, double fee) async {
    final db = await database;

    await db.update(
      'installments',
      {
        'lateFee': fee,
        'status': fee > 0 ? 'mora' : 'pendiente',
      },
      where: 'id = ?',
      whereArgs: [installmentId],
    );

    final instRow = await db.query(
      'installments',
      where: 'id = ?',
      whereArgs: [installmentId],
      limit: 1,
    );

    if (instRow.isNotEmpty) {
      final creditId = instRow.first['creditId'] as int;
      await recalcAndUpdateCreditStatus(creditId);
    }
  }

  Future<void> setInstallmentStatusMora(int installmentId) async {
    final db = await database;

    await db.update(
      'installments',
      {'status': 'mora'},
      where: 'id = ?',
      whereArgs: [installmentId],
    );

    final instRow = await db.query(
      'installments',
      where: 'id = ?',
      whereArgs: [installmentId],
      limit: 1,
    );

    if (instRow.isNotEmpty) {
      final creditId = instRow.first['creditId'] as int;
      await recalcAndUpdateCreditStatus(creditId);
    }
  }
}

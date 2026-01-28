import 'package:flutter/material.dart';
import '../../services/database_service.dart';
import '../../models/client_model.dart';
import '../../models/product_model.dart';
import '../../models/vendor_model.dart';
import '../../models/credit_model.dart';

import '../clients/client_form_page.dart';

class CreditFormPage extends StatefulWidget {
  const CreditFormPage({super.key});

  @override
  State<CreditFormPage> createState() => _CreditFormPageState();
}

class _CreditFormPageState extends State<CreditFormPage> {
  final DatabaseService _db = DatabaseService();
  final _formKey = GlobalKey<FormState>();

  List<Client> _clients = [];
  List<Product> _products = [];
  List<Vendor> _vendors = [];

  int? _clientId;
  int? _productId;
  int? _vendorId;

  String _responsable = 'cliente';
  bool _directSale = true;

  final _totalPrice = TextEditingController(); // En cash: aquí el usuario escribe el MONTO (principal)
  final _downPayment = TextEditingController(text: '0');
  final _installments = TextEditingController(text: '1');
  final _commissionPercent = TextEditingController(text: '0');

  // ✅ NUEVO: interés para préstamos (solo cash)
  final _interestPercent = TextEditingController(text: '0');

  String _paymentType = 'semanal';
  DateTime _startDate = DateTime.now();

  // Cálculos
  double _principal = 0; // solo cash (monto base)
  double _interestAmount = 0; // solo cash
  double _totalToCollect = 0; // total (en cash incluye interés; en físico equivale a totalPrice)
  double _financed = 0;
  double _installmentAmount = 0;
  double _commissionAmount = 0;

  Product? get _selectedProduct {
    final id = _productId;
    if (id == null) return null;
    try {
      return _products.firstWhere((p) => p.id == id);
    } catch (_) {
      return null;
    }
  }

  bool get _isCashLoan => (_selectedProduct?.isCash ?? false);

  @override
  void initState() {
    super.initState();
    _load();
    _recalc();
  }

  Future<void> _load() async {
    await _db.ensureCashLoanProduct();

    final c = await _db.getClients();
    final p = await _db.getProducts();
    final v = await _db.getVendors();

    if (!mounted) return;
    setState(() {
      _clients = c;
      _products = p;
      _vendors = v;
    });
  }

  @override
  void dispose() {
    _totalPrice.dispose();
    _downPayment.dispose();
    _installments.dispose();
    _commissionPercent.dispose();
    _interestPercent.dispose();
    super.dispose();
  }

  String _isoDateOnly(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  void _recalc() {
    final rawTotalOrPrincipal = double.tryParse(_totalPrice.text) ?? 0;
    final down = double.tryParse(_downPayment.text) ?? 0;
    final n = int.tryParse(_installments.text) ?? 0;

    // comisión sólo aplica en venta a cliente con vendedor intermediario, y NO cash
    double percent = 0;
    if (!_isCashLoan && _responsable == 'cliente' && !_directSale) {
      percent = double.tryParse(_commissionPercent.text) ?? 0;
    }

    // interés sólo aplica en cash
    final interestPct = _isCashLoan ? (double.tryParse(_interestPercent.text) ?? 0) : 0;

    // Validaciones base para cálculo
    if (rawTotalOrPrincipal <= 0 || n <= 0) {
      setState(() {
        _principal = 0;
        _interestAmount = 0;
        _totalToCollect = 0;
        _financed = 0;
        _installmentAmount = 0;
        _commissionAmount = 0;
      });
      return;
    }

    if (!_isCashLoan && (down < 0 || down > rawTotalOrPrincipal)) {
      setState(() {
        _principal = 0;
        _interestAmount = 0;
        _totalToCollect = 0;
        _financed = 0;
        _installmentAmount = 0;
        _commissionAmount = 0;
      });
      return;
    }

    if (_isCashLoan) {
      // ✅ CASH: totalPrice field = principal, pero el total a cobrar incluye interés
      final principal = rawTotalOrPrincipal;
      final interestAmount = principal * (interestPct / 100.0);
      final totalToCollect = principal + interestAmount;

      final financed = totalToCollect; // down fixed 0
      final per = financed / n;

      setState(() {
        _principal = principal;
        _interestAmount = interestAmount;
        _totalToCollect = totalToCollect;

        _financed = financed;
        _installmentAmount = per;

        _commissionAmount = 0;
      });
      return;
    }

    // ✅ FÍSICO (venta normal)
    final financed = rawTotalOrPrincipal - down;
    final per = financed / n;
    final commission = rawTotalOrPrincipal * (percent / 100.0);

    setState(() {
      _principal = 0;
      _interestAmount = 0;
      _totalToCollect = rawTotalOrPrincipal;

      _financed = financed;
      _installmentAmount = per;
      _commissionAmount = commission;
    });
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _startDate = picked);
      _recalc();
    }
  }

  void _setResponsable(String value) {
    // ✅ si es préstamo cash, no permitimos "vendedor (terceros)"
    if (_isCashLoan && value == 'vendedor') return;

    setState(() {
      _responsable = value;

      if (_responsable == 'vendedor') {
        _directSale = false;
        _clientId = null;
        _commissionPercent.text = '0';
      } else {
        _directSale = true;
        _vendorId = null;
        _commissionPercent.text = '0';
      }
    });

    _recalc();
  }

  void _applyCashLoanDefaults() {
    // ✅ préstamo: sin terceros, sin vendedor, sin comisión, down=0
    setState(() {
      _responsable = 'cliente';
      _directSale = true;
      _vendorId = null;
      _commissionPercent.text = '0';
      _downPayment.text = '0';
      if (_interestPercent.text.trim().isEmpty) _interestPercent.text = '0';
    });
  }

  String _prettyDbError(Object e) {
    final msg = e.toString();
    if (msg.contains('No hay stock disponible')) return 'No hay stock disponible para este producto.';
    if (msg.contains('Producto no existe')) return 'El producto seleccionado no existe o fue eliminado.';
    return 'No se pudo guardar el crédito: $msg';
  }

  Future<void> _openNewClientQuick() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ClientFormPage()),
    );

    final c = await _db.getClients();
    if (!mounted) return;

    setState(() {
      _clients = c;
      if (_clients.isNotEmpty) _clientId = _clients.first.id;
    });
  }

  Future<void> _selectCashLoanProduct() async {
    final cash = await _db.ensureCashLoanProduct();
    final p = await _db.getProducts();
    if (!mounted) return;

    setState(() {
      _products = p;
      _productId = cash.id;
      _totalPrice.text = ''; // monto lo escribe el usuario
      _interestPercent.text = _interestPercent.text.isEmpty ? '0' : _interestPercent.text;
    });

    _applyCashLoanDefaults();
    _recalc();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    if (_productId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecciona un producto')),
      );
      return;
    }

    // ✅ reglas préstamo cash: cliente obligatorio, sin terceros
    if (_isCashLoan) {
      if (_clientId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Selecciona un cliente')),
        );
        return;
      }
      _responsable = 'cliente';
      _directSale = true;
      _vendorId = null;
      _commissionPercent.text = '0';
      _downPayment.text = '0';
    }

    if (_responsable == 'cliente') {
      if (_clientId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Selecciona un cliente')),
        );
        return;
      }

      if (!_directSale && _vendorId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Selecciona un vendedor o activa Venta directa')),
        );
        return;
      }

      if (_directSale) {
        _vendorId = null;
        _commissionPercent.text = '0';
      }
    } else {
      if (_vendorId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Selecciona un vendedor responsable')),
        );
        return;
      }
      _clientId = null;
      _commissionPercent.text = '0';
    }

    _recalc();

    final principalOrTotal = double.tryParse(_totalPrice.text) ?? 0;
    final down = double.tryParse(_downPayment.text) ?? 0;
    final n = int.tryParse(_installments.text) ?? 0;

    if (_isCashLoan) {
      if (principalOrTotal <= 0 || n <= 0 || _installmentAmount <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Revisa monto, interés y cuotas')),
        );
        return;
      }
    } else {
      if (principalOrTotal <= 0 || n <= 0 || _installmentAmount <= 0 || down < 0 || down > principalOrTotal) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Revisa total/inicial/cuotas')),
        );
        return;
      }
    }

    final commissionPercent =
    (!_isCashLoan && _responsable == 'cliente' && !_directSale)
        ? (double.tryParse(_commissionPercent.text) ?? 0)
        : 0.0;

    // ✅ Guardado:
    // - En cash: totalPrice = total a cobrar (principal + interés)
    // - En físico: totalPrice = total
    final totalToSave = _isCashLoan ? _totalToCollect : principalOrTotal;

    final credit = Credit(
      clientId: _clientId,
      productId: _productId!,
      vendorId: _vendorId,
      totalPrice: totalToSave,
      downPayment: _isCashLoan ? 0.0 : down,
      financedAmount: _financed,
      installmentAmount: _installmentAmount,
      installmentsCount: n,
      paymentType: _paymentType,
      vendorCommissionPercent: commissionPercent,
      vendorCommissionAmount: _isCashLoan ? 0.0 : _commissionAmount,
      startDate: _isoDateOnly(_startDate),
      dueDay: _startDate.day,
      status: 'activo',
    );

    try {
      await _db.insertCreditAndGenerateInstallments(credit);
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_prettyDbError(e))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isResponsableCliente = _responsable == 'cliente';
    final showVendorAsIntermediary = isResponsableCliente && !_directSale && !_isCashLoan;
    final showVendorAsDebtor = _responsable == 'vendedor' && !_isCashLoan;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nueva venta a crédito'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              _sectionTitle('¿A quién se le cobra este crédito?'),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _choiceButton(
                      label: 'Cliente final',
                      selected: _responsable == 'cliente',
                      icon: Icons.person,
                      onTap: () => _setResponsable('cliente'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _choiceButton(
                      label: 'Vendedor (terceros)',
                      selected: _responsable == 'vendedor',
                      icon: Icons.badge,
                      onTap: _isCashLoan ? null : () => _setResponsable('vendedor'),
                      disabled: _isCashLoan,
                      disabledHint: 'No disponible en préstamo',
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(child: _sectionTitle('Producto')),
                  TextButton.icon(
                    onPressed: _selectCashLoanProduct,
                    icon: const Icon(Icons.payments),
                    label: const Text('Préstamo'),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              DropdownButtonFormField<int>(
                isExpanded: true,
                value: _productId,
                decoration: const InputDecoration(
                  labelText: 'Producto',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.inventory),
                ),
                items: _products.map((p) {
                  final label = p.isCash ? '${p.name} (Efectivo)' : '${p.name} (${p.category})';
                  return DropdownMenuItem(
                    value: p.id,
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      softWrap: false,
                    ),
                  );
                }).toList(),
                onChanged: (v) {
                  setState(() {
                    _productId = v;
                    final p = _selectedProduct;

                    // físico: autocompleta con salePrice
                    if (p != null && p.isPhysical) {
                      _totalPrice.text = p.salePrice.toStringAsFixed(2);
                    }

                    // cash: monto lo escribe el usuario, defaults
                    if (p != null && p.isCash) {
                      _totalPrice.text = '';
                      _applyCashLoanDefaults();
                    }
                  });
                  _recalc();
                },
                validator: (v) => v == null ? 'Seleccione un producto' : null,
              ),

              if (_isCashLoan) ...[
                const SizedBox(height: 8),
                const Text(
                  'Préstamo en efectivo: no afecta inventario/stock.\n'
                      'El interés se suma al total y se reparte en las cuotas.',
                  style: TextStyle(fontSize: 12),
                ),
              ],

              const SizedBox(height: 16),

              if (isResponsableCliente) ...[
                Row(
                  children: [
                    Expanded(child: _sectionTitle('Cliente')),
                    TextButton.icon(
                      onPressed: _openNewClientQuick,
                      icon: const Icon(Icons.person_add_alt_1),
                      label: const Text('Nuevo'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  isExpanded: true,
                  value: _clientId,
                  decoration: const InputDecoration(
                    labelText: 'Cliente',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.people),
                  ),
                  items: _clients
                      .map((c) => DropdownMenuItem(
                    value: c.id,
                    child: Text(
                      c.name,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ))
                      .toList(),
                  onChanged: (v) => setState(() => _clientId = v),
                  validator: (v) => v == null ? 'Seleccione un cliente' : null,
                ),
              ],

              const SizedBox(height: 16),

              // Vendedor (solo NO cash)
              if (!_isCashLoan) ...[
                if (isResponsableCliente) ...[
                  _sectionTitle('Vendedor (opcional)'),
                  const SizedBox(height: 8),
                  Card(
                    elevation: 0,
                    child: SwitchListTile(
                      value: _directSale,
                      title: const Text('Venta directa (yo)'),
                      subtitle: const Text('Activa esto si NO interviene un vendedor.'),
                      onChanged: (value) {
                        setState(() {
                          _directSale = value;
                          if (_directSale) {
                            _vendorId = null;
                            _commissionPercent.text = '0';
                          }
                        });
                        _recalc();
                      },
                    ),
                  ),
                ] else ...[
                  _sectionTitle('Vendedor responsable'),
                  const SizedBox(height: 8),
                ],
              ],

              if (showVendorAsIntermediary || showVendorAsDebtor) ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  isExpanded: true,
                  value: _vendorId,
                  decoration: InputDecoration(
                    labelText: showVendorAsDebtor ? 'Vendedor (deudor)' : 'Vendedor',
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.badge),
                  ),
                  items: _vendors
                      .map((v) => DropdownMenuItem(
                    value: v.id,
                    child: Text(
                      v.name,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ))
                      .toList(),
                  onChanged: (v) {
                    setState(() {
                      _vendorId = v;

                      if (showVendorAsIntermediary && v != null) {
                        final vendor = _vendors.firstWhere((x) => x.id == v);
                        _commissionPercent.text = vendor.commissionPercent.toStringAsFixed(2);
                      }

                      if (showVendorAsDebtor) {
                        _commissionPercent.text = '0';
                      }
                    });
                    _recalc();
                  },
                  validator: (v) {
                    if ((showVendorAsDebtor || showVendorAsIntermediary) && v == null) {
                      return 'Seleccione un vendedor';
                    }
                    return null;
                  },
                ),
              ],

              if (showVendorAsIntermediary) ...[
                const SizedBox(height: 12),
                _numField(
                  _commissionPercent,
                  'Comisión % (editable)',
                  icon: Icons.percent,
                  onChanged: (_) => _recalc(),
                ),
              ],

              const SizedBox(height: 16),
              _sectionTitle('Condiciones del crédito'),
              const SizedBox(height: 8),

              _numField(
                _totalPrice,
                _isCashLoan ? 'Monto del préstamo' : 'Precio total (tu precio)',
                icon: Icons.attach_money,
                onChanged: (_) => _recalc(),
              ),

              // ✅ NUEVO: interés % sólo para cash
              if (_isCashLoan) ...[
                const SizedBox(height: 12),
                _numField(
                  _interestPercent,
                  'Interés %',
                  icon: Icons.percent,
                  onChanged: (_) => _recalc(),
                  allowZero: true,
                ),
              ],

              const SizedBox(height: 12),

              // Inicial: en préstamo bloqueado en 0
              TextFormField(
                controller: _downPayment,
                enabled: !_isCashLoan,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Inicial',
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.payments),
                  helperText: _isCashLoan ? 'En préstamo se fija en 0' : null,
                ),
                onChanged: (_) => _recalc(),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Campo obligatorio';
                  final n = double.tryParse(v);
                  if (n == null) return 'Valor inválido';
                  if (n < 0) return 'No puede ser negativo';
                  return null;
                },
              ),

              const SizedBox(height: 12),
              _numField(
                _installments,
                'Cantidad de cuotas',
                icon: Icons.format_list_numbered,
                onChanged: (_) => _recalc(),
                isInt: true,
              ),

              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _paymentType,
                decoration: const InputDecoration(
                  labelText: 'Modalidad',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.calendar_month),
                ),
                items: const [
                  DropdownMenuItem(value: 'semanal', child: Text('Semanal')),
                  DropdownMenuItem(value: 'quincenal', child: Text('Quincenal')),
                  DropdownMenuItem(value: 'mensual', child: Text('Mensual')),
                ],
                onChanged: (v) => setState(() => _paymentType = v ?? 'semanal'),
              ),

              const SizedBox(height: 12),
              Card(
                elevation: 0,
                child: ListTile(
                  leading: const Icon(Icons.event),
                  title: Text('Fecha inicio: ${_isoDateOnly(_startDate)}'),
                  subtitle: Text('Día de vencimiento: ${_startDate.day}'),
                  trailing: const Icon(Icons.edit_calendar),
                  onTap: _pickStartDate,
                ),
              ),

              const SizedBox(height: 12),
              Card(
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Resumen', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),

                      if (_isCashLoan) ...[
                        _kv('Monto', '\$${_principal.toStringAsFixed(2)}'),
                        _kv('Interés', '\$${_interestAmount.toStringAsFixed(2)}'),
                        _kv('Total a cobrar', '\$${_totalToCollect.toStringAsFixed(2)}'),
                      ] else ...[
                        _kv('Total', '\$${_totalToCollect.toStringAsFixed(2)}'),
                      ],

                      _kv('Financiado', '\$${_financed.toStringAsFixed(2)}'),
                      _kv('Cuota', '\$${_installmentAmount.toStringAsFixed(2)}'),
                      _kv(
                        'Comisión vendedor',
                        _isCashLoan ? '\$0.00' : '\$${_commissionAmount.toStringAsFixed(2)}',
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),
              SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _save,
                  icon: const Icon(Icons.save),
                  label: const Text('Guardar crédito'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold));
  }

  Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(k),
          Text(v, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _choiceButton({
    required String label,
    required bool selected,
    required IconData icon,
    VoidCallback? onTap,
    bool disabled = false,
    String? disabledHint,
  }) {
    final effectiveOnTap = disabled ? null : onTap;
    final borderColor = selected ? Colors.blue : Colors.grey.shade400;
    final color = selected ? Colors.blue.withOpacity(0.08) : Colors.transparent;

    return InkWell(
      onTap: effectiveOnTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: disabled ? Colors.grey.shade300 : borderColor,
            width: selected ? 2 : 1,
          ),
          color: disabled ? Colors.grey.shade100 : color,
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: disabled ? Colors.grey : null),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                      color: disabled ? Colors.grey : null,
                    ),
                  ),
                ),
              ],
            ),
            if (disabled && disabledHint != null) ...[
              const SizedBox(height: 4),
              Text(
                disabledHint,
                style: const TextStyle(fontSize: 11, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _numField(
      TextEditingController c,
      String label, {
        required void Function(String) onChanged,
        bool isInt = false,
        IconData? icon,
        bool allowZero = false,
      }) {
    return TextFormField(
      controller: c,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        prefixIcon: icon != null ? Icon(icon) : null,
      ),
      onChanged: onChanged,
      validator: (v) {
        if (v == null || v.trim().isEmpty) return 'Campo obligatorio';
        final n = isInt ? int.tryParse(v) : double.tryParse(v);
        if (n == null) return 'Valor inválido';

        if (isInt) {
          final vi = int.tryParse(v) ?? 0;
          if (vi <= 0) return 'Debe ser mayor que 0';
        } else {
          final vd = double.tryParse(v) ?? 0;
          if (!allowZero && vd <= 0) return 'Debe ser mayor que 0';
          if (allowZero && vd < 0) return 'No puede ser negativo';
        }

        return null;
      },
    );
  }
}

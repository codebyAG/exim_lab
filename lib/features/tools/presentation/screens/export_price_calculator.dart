import 'package:exim_lab/core/services/analytics_service.dart';
import 'package:exim_lab/core/widgets/floating_help_button.dart';
import 'package:exim_lab/features/tools/data/models/export_costing.dart';
import 'package:exim_lab/features/tools/presentation/widgets/export_calc_widgets.dart';
import 'package:exim_lab/localization/app_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

const _units = ['KG', 'MT', 'PCS', 'BOX', 'LTR'];
const _containerSizes = ['20 FT', '40 FT', '40 FT HC'];
const _ports = [
  'Nhava Sheva',
  'Mundra',
  'Pipavav',
  'Hazira',
  'Chennai',
  'Kolkata',
  'Cochin',
  'Visakhapatnam',
];

/// Intro page followed by a five-step costing wizard.
class ExportPriceCalculatorScreen extends StatefulWidget {
  const ExportPriceCalculatorScreen({super.key});

  @override
  State<ExportPriceCalculatorScreen> createState() =>
      _ExportPriceCalculatorScreenState();
}

class _ExportPriceCalculatorScreenState
    extends State<ExportPriceCalculatorScreen> {
  static const _intro = -1;
  static const _resultsStep = 4;

  final _formKey = GlobalKey<FormState>();
  final _product = TextEditingController();
  final _quantity = TextEditingController();
  final _unitCost = TextEditingController();
  final _originIcd = TextEditingController();
  final _profit = TextEditingController(text: '20');
  final Map<String, TextEditingController> _charges = {
    for (final key in [...factoryCostKeys, ...icdCostKeys, ...portCostKeys])
      key: TextEditingController(),
  };

  int _step = _intro;
  String _unit = _units.first;
  bool _fcl = true;
  String _containerSize = _containerSizes.first;
  bool _byRail = true;
  String _port = _ports.first;
  Incoterm _incoterm = Incoterm.fob;

  @override
  void initState() {
    super.initState();
    // Deferred: it can't be rebuilt while this screen is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) FloatingHelpButton.visible.value = false;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FloatingHelpButton.visible.value = true;
    });
    for (final c in [
      _product,
      _quantity,
      _unitCost,
      _originIcd,
      _profit,
      ..._charges.values,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  double _value(TextEditingController c) => double.tryParse(c.text) ?? 0;

  ExportCosting get _costing => ExportCosting(
    quantity: _value(_quantity),
    unitCost: _value(_unitCost),
    profitPercent: _value(_profit),
    incoterm: _incoterm,
    charges: _charges.map((k, c) => MapEntry(k, _value(c))),
  );

  AppLocalizations get _t => AppLocalizations.of(context);

  void _goTo(int step) {
    FocusScope.of(context).unfocus();
    setState(() => _step = step);
  }

  void _next() {
    if (_step == 0 && !_formKey.currentState!.validate()) return;
    if (_step + 1 == _resultsStep) {
      context.read<AnalyticsService>().logToolUse(
        toolName: 'Export Price Calculator',
        action: 'Calculate',
      );
    }
    _goTo(_step + 1);
  }

  void _back() => _goTo(_step - 1);

  void _refresh() => setState(() {});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Back walks the wizard one step at a time before leaving.
      canPop: _step == _intro,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
        appBar: AppBar(
          backgroundColor: calcNavy,
          foregroundColor: Colors.white,
          iconTheme: const IconThemeData(color: Colors.white),
          centerTitle: true,
          title: Text(
            _t.translate('export_calc_title'),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        body: SafeArea(
          child: _step == _intro
              ? _introPage()
              : Column(
                  children: [
                    CalcStepper(current: _step, onTap: _goTo),
                    Expanded(
                      child: SingleChildScrollView(
                        // A new key per step starts each page at the top.
                        key: ValueKey(_step),
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        child: _stepBody(),
                      ),
                    ),
                    _bottomBar(),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _stepBody() {
    switch (_step) {
      case 0:
        return _detailsStep();
      case 1:
        return _chargesStep(
          number: 2,
          icon: Icons.factory_rounded,
          titleKey: 'xc_factory_title',
          subtitleKey: 'xc_factory_subtitle',
          totalKey: 'xc_factory_total',
          keys: factoryCostKeys,
          total: _costing.factoryTotal,
        );
      case 2:
        return _chargesStep(
          number: 3,
          icon: Icons.train_rounded,
          titleKey: 'xc_icd_title',
          subtitleKey: 'xc_icd_subtitle',
          totalKey: 'xc_icd_total',
          keys: icdCostKeys,
          total: _costing.icdTotal,
        );
      case 3:
        return _chargesStep(
          number: 4,
          icon: Icons.anchor_rounded,
          titleKey: 'xc_port_title',
          subtitleKey: 'xc_port_subtitle',
          totalKey: 'xc_port_total',
          keys: portCostKeys,
          total: _costing.portTotal,
          header: _profitField(),
        );
      default:
        return _resultsPage();
    }
  }

  // ───────────────────────── intro ─────────────────────────

  Widget _introPage() {
    const flow = [
      (Icons.inventory_2_rounded, 'xc_flow_details', 'xc_flow_details_sub'),
      (Icons.factory_rounded, 'xc_flow_factory', 'xc_flow_factory_sub'),
      (Icons.train_rounded, 'xc_flow_icd', 'xc_flow_icd_sub'),
      (Icons.directions_boat_rounded, 'xc_flow_port', 'xc_flow_port_sub'),
      (Icons.payments_rounded, 'xc_flow_final', 'xc_flow_final_sub'),
    ];
    final theme = Theme.of(context);

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        // Placeholder art until the original ship image is provided.
        Container(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [calcNavy, calcBlue],
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _t.translate('export_calc_title'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _t.translate('xc_intro'),
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: calcGold,
                        foregroundColor: calcNavy,
                      ),
                      onPressed: () => _goTo(0),
                      iconAlignment: IconAlignment.end,
                      icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                      label: Text(
                        _t.translate('xc_get_started'),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.directions_boat_filled_rounded,
                color: Colors.white24,
                size: 96,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _t.translate('xc_flow_heading'),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              for (final (i, item) in flow.indexed)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: calcBlue.withValues(alpha: 0.1),
                    child: Icon(item.$1, color: calcBlue),
                  ),
                  title: Text(
                    '${i + 1}. ${_t.translate(item.$2)}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(_t.translate(item.$3)),
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ───────────────────────── step 1 ─────────────────────────

  Widget _detailsStep() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CalcSectionHeader(
            icon: Icons.directions_boat_rounded,
            title: '1. ${_t.translate('xc_details_title')}',
            subtitle: _t.translate('xc_details_subtitle'),
          ),
          _label('xc_product_name', required: true),
          TextFormField(
            controller: _product,
            textInputAction: TextInputAction.next,
            decoration: calcDecoration(context),
            validator: (v) =>
                (v ?? '').trim().isEmpty ? _t.translate('xc_required') : null,
          ),
          _gap,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _label('xc_quantity', required: true),
                    _positiveNumber(_quantity),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _label('xc_unit', required: true),
                    _dropdown<String>(_unit, {
                      for (final u in _units) u: u,
                    }, (v) => _unit = v),
                  ],
                ),
              ),
            ],
          ),
          _gap,
          _label('xc_shipment_type'),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            style: _segmentStyle,
            segments: const [
              ButtonSegment(value: true, label: Text('FCL')),
              ButtonSegment(value: false, label: Text('LCL')),
            ],
            selected: {_fcl},
            onSelectionChanged: (s) => setState(() => _fcl = s.first),
          ),
          if (_fcl) ...[
            _gap,
            _label('xc_container_size'),
            _dropdown<String>(_containerSize, {
              for (final s in _containerSizes) s: s,
            }, (v) => _containerSize = v),
          ],
          _gap,
          _label('xc_transport'),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            style: _segmentStyle,
            segments: [
              ButtonSegment(value: true, label: Text(_t.translate('xc_rail'))),
              ButtonSegment(value: false, label: Text(_t.translate('xc_road'))),
            ],
            selected: {_byRail},
            onSelectionChanged: (s) => setState(() => _byRail = s.first),
          ),
          _gap,
          _label('xc_origin_icd'),
          TextFormField(
            controller: _originIcd,
            decoration: calcDecoration(context, hint: 'ICD Tughlakabad'),
          ),
          _gap,
          _label('xc_destination_port'),
          _dropdown<String>(_port, {
            for (final p in _ports) p: p,
          }, (v) => _port = v),
          _gap,
          _label('xc_incoterm'),
          _dropdown<Incoterm>(_incoterm, {
            for (final i in Incoterm.values) i: i.code,
          }, (v) => _incoterm = v),
          _gap,
          _label('xc_unit_cost', args: {'unit': _unit}, required: true),
          _positiveNumber(_unitCost),
          _gap,
          Row(
            children: [
              const Icon(Icons.info_rounded, color: calcBlue, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text(_t.translate('xc_tip'))),
            ],
          ),
        ],
      ),
    );
  }

  static const _gap = SizedBox(height: 14);

  static final _segmentStyle = SegmentedButton.styleFrom(
    selectedBackgroundColor: calcBlue,
    selectedForegroundColor: Colors.white,
  );

  Widget _label(
    String key, {
    bool required = false,
    Map<String, String>? args,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        '${_t.translate(key, args: args)}${required ? ' *' : ''}',
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
      ),
    );
  }

  Widget _positiveNumber(TextEditingController controller) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.next,
      inputFormatters: [decimalInput],
      decoration: calcDecoration(context),
      validator: (v) => (double.tryParse(v ?? '') ?? 0) > 0
          ? null
          : _t.translate('xc_required'),
    );
  }

  Widget _dropdown<T>(
    T value,
    Map<T, String> options,
    ValueChanged<T> onChanged,
  ) {
    return DropdownButtonFormField<T>(
      initialValue: value,
      isExpanded: true,
      decoration: calcDecoration(context),
      items: [
        for (final e in options.entries)
          DropdownMenuItem(value: e.key, child: Text(e.value)),
      ],
      onChanged: (v) {
        if (v != null) setState(() => onChanged(v));
      },
    );
  }

  // ───────────────────────── steps 2–4 ─────────────────────────

  Widget _chargesStep({
    required int number,
    required IconData icon,
    required String titleKey,
    required String subtitleKey,
    required String totalKey,
    required List<String> keys,
    required double total,
    Widget? header,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CalcSectionHeader(
          icon: icon,
          title: '$number. ${_t.translate(titleKey)}',
          subtitle: _t.translate(subtitleKey),
        ),
        ?header,
        for (final key in keys)
          CalcChargeRow(
            key: ValueKey(key),
            label: _t.translate(key),
            controller: _charges[key]!,
            onChanged: _refresh,
            excludedNote: isChargeIncluded(key, _incoterm)
                ? null
                : _t.translate(
                    'xc_not_in_price',
                    args: {'incoterm': _incoterm.code},
                  ),
          ),
        CalcAmountRow(
          label: _t.translate(totalKey),
          amount: formatRupees(total),
          color: calcBlue.withValues(alpha: 0.1),
          strong: true,
        ),
      ],
    );
  }

  Widget _profitField() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: CalcChargeRow(
        label: _t.translate('xc_profit_percent'),
        controller: _profit,
        onChanged: _refresh,
      ),
    );
  }

  // ───────────────────────── results ─────────────────────────

  Widget _resultsPage() {
    final c = _costing;
    final theme = Theme.of(context);
    final percent = _profit.text.isEmpty ? '0' : _profit.text;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.check_circle_rounded, color: calcGreen, size: 56),
        const SizedBox(height: 8),
        Text(
          _t.translate('xc_ready'),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: calcGreen,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          [
            _product.text.trim(),
            '${_quantity.text} $_unit',
            _fcl ? 'FCL $_containerSize' : 'LCL',
            _t.translate(_byRail ? 'xc_rail' : 'xc_road'),
            [
              _originIcd.text.trim(),
              _port,
            ].where((s) => s.isNotEmpty).join(' → '),
          ].join(' · '),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        CalcAmountRow(
          label: _t.translate('xc_total_product'),
          amount: formatRupees(c.productCost),
        ),
        CalcAmountRow(
          label: _t.translate('xc_total_logistics'),
          amount: formatRupees(c.logisticsCost),
        ),
        CalcAmountRow(
          label: _t.translate('xc_total_export'),
          amount: formatRupees(c.totalCost),
          strong: true,
        ),
        CalcAmountRow(
          label: _t.translate('xc_profit_line', args: {'percent': percent}),
          amount: formatRupees(c.profit),
          color: calcGreen.withValues(alpha: 0.15),
        ),
        Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF0B6B3A),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Text(
                _t.translate(
                  'xc_final_price',
                  args: {'incoterm': _incoterm.code},
                ),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              FittedBox(
                child: Text(
                  formatRupees(c.finalPrice),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),
        CalcAmountRow(
          label: _t.translate('xc_price_per_unit', args: {'unit': _unit}),
          amount: formatRupees(c.pricePerUnit, alwaysPaise: true),
          strong: true,
        ),
      ],
    );
  }

  // ───────────────────────── bottom bar ─────────────────────────

  Widget _bottomBar() {
    const nextKeys = [
      'xc_next_factory',
      'xc_next_icd',
      'xc_next_port',
      'xc_calculate_final',
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Row(
        children: [
          OutlinedButton.icon(
            onPressed: _back,
            icon: const Icon(Icons.arrow_back_rounded, size: 18),
            label: Text(_t.translate('xc_back')),
          ),
          const SizedBox(width: 12),
          if (_step < _resultsStep)
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: calcBlue),
                onPressed: _next,
                child: Text(
                  _t.translate(nextKeys[_step]),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

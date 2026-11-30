import 'package:exim_lab/features/tools/data/models/export_costing.dart';
import 'package:flutter_test/flutter_test.dart';

// The figures from the design mockup.
Map<String, double> _charges() => {
  ...Map.fromIterables(factoryCostKeys, [3000, 4000, 2000, 12000, 1500, 1000]),
  ...Map.fromIterables(icdCostKeys, [4000, 18000, 1500, 1000, 500, 1000, 1000]),
  ...Map.fromIterables(portCostKeys, [
    8000, 1500, 5000, 2000, 2500, 1000, 40000, 5000, //
  ]),
};

ExportCosting _costing(Incoterm incoterm, {double quantity = 25000}) =>
    ExportCosting(
      quantity: quantity,
      unitCost: 20,
      profitPercent: 20,
      incoterm: incoterm,
      charges: _charges(),
    );

void main() {
  test('FOB leaves out ocean freight and insurance', () {
    final c = _costing(Incoterm.fob);
    expect(c.productCost, 500000);
    expect(c.factoryTotal, 23500);
    expect(c.icdTotal, 27000);
    expect(c.portTotal, 20000);
    expect(c.totalCost, 570500);
    expect(c.profit, 114100);
    expect(c.finalPrice, 684600);
    expect(c.pricePerUnit, closeTo(27.38, 0.005));
  });

  test('CFR adds freight only', () {
    expect(_costing(Incoterm.cfr).totalCost, 610500);
    expect(_costing(Incoterm.cfr).finalPrice, 732600);
  });

  test('CIF adds freight and insurance', () {
    final c = _costing(Incoterm.cif);
    expect(c.totalCost, 615500);
    expect(c.finalPrice, 738600);
    expect(c.pricePerUnit, closeTo(29.54, 0.005));
  });

  test('zero quantity does not divide by zero', () {
    expect(_costing(Incoterm.fob, quantity: 0).pricePerUnit, 0);
  });
}

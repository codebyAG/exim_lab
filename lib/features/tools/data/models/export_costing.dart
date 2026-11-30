// Costing rules for the Export Price Calculator.

/// Which party pays the sea leg decides what goes into the price.
enum Incoterm {
  /// Seller's costs end once the goods are on board.
  fob('FOB'),

  /// FOB plus ocean freight.
  cfr('CFR'),

  /// CFR plus marine insurance.
  cif('CIF');

  final String code;
  const Incoterm(this.code);

  bool get includesFreight => this != Incoterm.fob;
  bool get includesInsurance => this == Incoterm.cif;
}

const factoryCostKeys = [
  'xc_empty_container',
  'xc_stuffing',
  'xc_loading_labour',
  'xc_factory_transport',
  'xc_toll_permit',
  'xc_other_factory',
];

const icdCostKeys = [
  'xc_icd_handling',
  'xc_rail_freight',
  'xc_lift',
  'xc_icd_storage',
  'xc_vgm',
  'xc_icd_documentation',
  'xc_icd_other',
];

const oceanFreightKey = 'xc_ocean_freight';
const marineInsuranceKey = 'xc_marine_insurance';

const portCostKeys = [
  'xc_port_thc',
  'xc_port_handling',
  'xc_cha',
  'xc_shipping_docs',
  'xc_bl_seal',
  'xc_port_other',
  oceanFreightKey,
  marineInsuranceKey,
];

/// Whether the charge [key] is part of the price under [incoterm].
bool isChargeIncluded(String key, Incoterm incoterm) {
  if (key == oceanFreightKey) return incoterm.includesFreight;
  if (key == marineInsuranceKey) return incoterm.includesInsurance;
  return true;
}

class ExportCosting {
  final double quantity;
  final double unitCost;
  final double profitPercent;
  final Incoterm incoterm;

  /// Amount per charge key; missing keys count as zero.
  final Map<String, double> charges;

  const ExportCosting({
    required this.quantity,
    required this.unitCost,
    required this.profitPercent,
    required this.incoterm,
    required this.charges,
  });

  double _sum(List<String> keys) => keys
      .where((k) => isChargeIncluded(k, incoterm))
      .fold(0, (total, k) => total + (charges[k] ?? 0));

  double get productCost => quantity * unitCost;
  double get factoryTotal => _sum(factoryCostKeys);
  double get icdTotal => _sum(icdCostKeys);
  double get portTotal => _sum(portCostKeys);
  double get logisticsCost => factoryTotal + icdTotal + portTotal;
  double get totalCost => productCost + logisticsCost;

  /// Markup on total cost.
  double get profit => totalCost * profitPercent / 100;
  double get finalPrice => totalCost + profit;
  double get pricePerUnit => quantity > 0 ? finalPrice / quantity : 0;
}

import 'invoice_details.dart';

class Invoice {
  final int id;
  final String orderCode;
  final String memberId;
  final String receiverName;
  final String receiverPhone;
  final String shippingAddress;
  final String? orderNote;
  final double totalAmount;
  final String orderStatus;
  final String paymentMethod;
  final String paymentStatus;
  final DateTime orderDate;
  final List<InvoiceDetails> items;

  Invoice({
    required this.id,
    required this.orderCode,
    required this.memberId,
    required this.receiverName,
    required this.receiverPhone,
    required this.shippingAddress,
    this.orderNote,
    required this.totalAmount,
    required this.orderStatus,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.orderDate,
    this.items = const [],
  });

  factory Invoice.fromJson(Map<String, dynamic> json) {
    return Invoice(
      id: json['id'] ?? 0,
      orderCode: json['orderCode'] ?? 'ORD-${json['id'] ?? 0}',
      memberId: json['userId']?.toString() ?? json['memberId']?.toString() ?? '',
      receiverName: json['receiverName'] ?? '',
      receiverPhone: json['receiverPhone'] ?? '',
      shippingAddress: json['shippingAddress'] ?? '',
      orderNote: json['orderNote'],
      totalAmount: (json['totalAmount'] ?? 0).toDouble(),
      orderStatus: json['orderStatus'] ?? 'Pending',
      paymentMethod: json['paymentMethod'] ?? 'COD',
      paymentStatus: json['paymentStatus'] ?? 'Unpaid',
      orderDate: json['orderDate'] != null
          ? DateTime.tryParse(json['orderDate']) ?? DateTime.now()
          : DateTime.now(),
      items: (json['items'] as List<dynamic>?)
              ?.map((i) => InvoiceDetails.fromJson(i))
              .toList() ??
          [],
    );
  }

  factory Invoice.fromMap(Map<String, dynamic> map) => Invoice.fromJson(map);
}

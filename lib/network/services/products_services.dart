import 'dart:developer';

import 'package:app/data/constants/api_constants.dart';
import 'package:app/models/product/product_model.dart';
import 'package:app/network/dio_helper.dart';

class ProductsServices {
  static String endPoint = EndPoints.products;

  static Future<List<ProductModel>> getData({int page = 1, int perPage = 20}) async {
    try {
      var result = await DioHelper.get(
        path: endPoint,
        queryParameters: {'page': page, 'per_page': perPage},
      );

      if (result.statusCode == 200) {
        log('Get $endPoint Success');
        final List<ProductModel> items = [];
        final payload = result.data['data'];
        final List<dynamic> rows = payload is Map && payload['data'] is List
            ? payload['data'] as List<dynamic>
            : (payload is List ? payload : <dynamic>[]);
        for (var element in rows) {
          items.add(ProductModel.fromJson(element));
        }
        return items;
      }
      log('Unable To Get $endPoint status=${result.statusCode}');
      throw Exception('Unable to get products (${result.statusCode})');
    } catch (e) {
      log('$e');
      rethrow;
    }
  }

  static Future<List<ProductModel>> getAllData({int page = 1, int perPage = 20}) {
    return getData(page: page, perPage: perPage);
  }
}

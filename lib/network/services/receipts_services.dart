import 'dart:developer';

import 'package:app/data/constants/api_constants.dart';
import 'package:app/models/receipt/receipt_model.dart';
import 'package:app/network/dio_helper.dart';

class ReceiptsServices {
  static String endPoint = EndPoints.receipts;
  
  /// Get receipts with optional pagination, filtering, and search
  /// - [page]: The page number (default: null = all receipts)
  /// - [perPage]: Items per page (default: 20)
  /// - [status]: Filter by status
  /// - [search]: Search query
  static Future<List<ReceiptModel>> getData({
    int? page,
    int? perPage,
    String? status,
    String? search,
  }) async {
    try {
      // Build query parameters
      Map<String, dynamic> queryParams = {};
      
      if (page != null) {
        queryParams['page'] = page;
        queryParams['per_page'] = perPage ?? 20;
      }
      if (status != null && status.isNotEmpty) {
        queryParams['status'] = status;
      }
      if (search != null && search.isNotEmpty) {
        queryParams['search'] = search;
      }

      if (page == null) {
        queryParams['page'] = 1;
        queryParams['per_page'] = perPage ?? 20;
      }

      var result = await DioHelper.get(
        path: endPoint,
        queryParameters: queryParams.isNotEmpty ? queryParams : null,
      );


      if (result.statusCode == 200) {
        log('Get $endPoint Success (Page: ${page ?? 'all'})');
        
        // Handle both nested and simple response formats
        dynamic receiptsData;
        if (result.data['data'] != null) {
          if (result.data['data']['data'] != null) {
            receiptsData = result.data['data']['data'];
          } else {
            receiptsData = result.data['data'];
          }
        } else {
          receiptsData = result.data;
        }

        final List<ReceiptModel> items = [];
        if (receiptsData is List) {
          for (var element in receiptsData) {
            items.add(ReceiptModel.fromJson(element));
          }
        }
        return items;
      } else {
        log('Unable To Get $endPoint');
        log(result.data.toString());
        throw Exception('Unable to get receipts (${result.statusCode})');
      }
    } catch (e) {
      log('Error in ReceiptsServices.getData: $e');
      rethrow;
    }
  }

  /// Get receipts with full pagination metadata
  static Future<Map<String, dynamic>?> getPaginatedReceipts({
    int page = 1,
    int perPage = 20,
    String? status,
    String? search,
  }) async {
    try {
      Map<String, dynamic> queryParams = {
        'page': page,
        'per_page': perPage,
      };
      
      if (status != null && status.isNotEmpty) {
        queryParams['status'] = status;
      }
      if (search != null && search.isNotEmpty) {
        queryParams['search'] = search;
      }

      var result = await DioHelper.get(
        path: endPoint,
        queryParameters: queryParams,
      );

      if (result.statusCode == 200) {
        log('📊 Receipts pagination info: Page $page, Per Page: $perPage');
        
        // Handle nested response format (data.data)
        if (result.data['data'] != null && result.data['data']['data'] != null) {
          return {
            'data': result.data['data']['data'],
            'current_page': result.data['data']['current_page'] ?? page,
            'last_page': result.data['data']['last_page'] ?? 1,
            'total': result.data['data']['total'] ?? 0,
            'next_page_url': result.data['data']['next_page_url'],
          };
        }
        
        // Handle simple response format
        return {
          'data': result.data['data'] ?? [],
          'current_page': result.data['current_page'] ?? page,
          'last_page': result.data['last_page'] ?? 1,
          'total': result.data['total'] ?? 0,
        };
      } else {
        log('❌ Unable to get paginated receipts');
        return null;
      }
    } catch (e) {
      log('❌ Error in getPaginatedReceipts: $e');
      return null;
    }
  }
}

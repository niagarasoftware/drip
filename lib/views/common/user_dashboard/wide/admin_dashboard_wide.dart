import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../models/admin_dealer/stock_model.dart';
import '../../../../providers/special_day_wish_provider.dart';
import '../../../../utils/enums.dart';
import '../../widgets/special_day_wish_banner.dart';
import '../widgets/analytics_view.dart';
import '../widgets/customer_view.dart';
import '../widgets/product_view.dart';

class AdminDashboardWide extends StatelessWidget {
  const AdminDashboardWide({super.key});

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) {
        context.read<SpecialDayWishProvider>().triggerBackgroundSync();
      }
    });

    return Scaffold(
      body: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  const SpecialDayWishBanner(),
                  SizedBox(
                    width: MediaQuery.sizeOf(context).width,
                    height: 400,
                    child: const AnalyticsView(screenType: 'Wide', userType: 1),
                  ),
                  const ProductView(isWideScreen: true),
                ],
              ),
            ),
          ),
          SizedBox(
            width: 325,
            height: MediaQuery.sizeOf(context).height,
            child: CustomerView(
              role: UserRole.admin,
              isNarrow: false,
              onCustomerProductChanged: (String action, List<StockModel> updatedProducts) {
                debugPrint('Action: $action');
                debugPrint('Updated products count: ${updatedProducts.length}');
              },
            ),
          ),
        ],
      ),
    );
  }
}

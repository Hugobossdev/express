import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/repositories/http_api_client.dart';
import 'cake_quotes_page.dart';

/// The existing route now always reads the server catalogue and quotes.
class CakeBuilderPage extends StatelessWidget {
  const CakeBuilderPage({super.key, this.productId, this.variantId});
  final String? productId, variantId;
  @override
  Widget build(BuildContext context) => productId == null
      ? const CakeQuotesPage()
      : CakeRequestPage(
          api: context.read<HttpApiClient>(),
          initialProductId: productId,
          initialVariantId: variantId,
        );
}

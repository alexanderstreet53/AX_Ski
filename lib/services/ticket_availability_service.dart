import 'package:http/http.dart' as http;

class TicketAvailabilityService {
  static const ticketsUrl =
      'https://www.ax.ski/fr/acheter-mon-forfait';

  Future<bool?> checkTicketsAvailable() async {
    // Best-effort: return `null` when we can't confidently determine availability.
    try {
      final resp = await http.get(
        Uri.parse(ticketsUrl),
        headers: const {
          'User-Agent': 'Mozilla/5.0 (compatible; AxSkiApp/1.0)',
          'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        },
      );
      if (resp.statusCode < 200 || resp.statusCode >= 300) return null;

      final html = resp.body.toLowerCase();

      // Heuristics:
      // - Axess pages often include “Book now”.
      // - Some products may still be sold out.
      if (html.contains('sold out') ||
          html.contains('out of stock') ||
          html.contains('epuise') ||
          html.contains('\u00e9puis\u00e9')) {
        return false;
      }
      if (html.contains('book now') ||
          html.contains('add to cart') ||
          html.contains('ajouter au panier') ||
          html.contains('acheter')) {
        return true;
      }

      // Some SPAs embed initial state as JSON; try a couple of common hints.
      if (html.contains("\"available\":true") || html.contains("\"isavailable\":true")) return true;
      if (html.contains("\"available\":false") || html.contains("\"isavailable\":false")) return false;

      return null;
    } catch (_) {
      return null;
    }
  }
}


import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/guide.dart';
import '../data/local_learning_resources.dart';
import '../utils/link_utils.dart';

class GuideService {
  // point to the collection you updated in Firestore
  final _col = FirebaseFirestore.instance.collection('learningResources');

  Future<List<Guide>> fetchGuides({
    String? tag,
    String? query,
    int limit = 50,
  }) async {
    Query q = _col.orderBy('createdAt', descending: true).limit(limit);
    if (tag != null && tag.isNotEmpty) {
      q = q.where('tags', arrayContains: tag);
    }
    final snap = await q.get();
    // debug
    // ignore: avoid_print
    print('DEBUG: fetched ${snap.docs.length} docs from learningResources');

    // Prefer curated locals first so they win dedupe (fixes bad Firestore links)
    var guides = kLocalLearningResources
        .map(
          (m) => Guide.fromMap(m['id'] as String, Map<String, dynamic>.from(m)),
        )
        .toList();

    // Then add Firestore docs
    guides.addAll(
      snap.docs
          .map((d) => Guide.fromMap(d.id, d.data() as Map<String, dynamic>))
          .toList(),
    );

    // Filter out invalid links (placeholder images, etc.)
    guides = guides.where((g) {
      final link = g.videoUrl ?? g.url;
      return isValidExternalLink(link);
    }).toList();

    // Dedupe by title+url
    final seen = <String>{};
    guides = guides.where((g) {
      final key = '${g.title.toLowerCase()}|${(g.url ?? g.videoUrl ?? '')}';
      if (seen.contains(key)) return false;
      seen.add(key);
      return true;
    }).toList();

    if (query != null && query.isNotEmpty) {
      final ql = query.toLowerCase();
      guides = guides
          .where(
            (g) =>
                g.title.toLowerCase().contains(ql) ||
                (g.summary ?? '').toLowerCase().contains(ql) ||
                (g.bodyMarkdown ?? '').toLowerCase().contains(ql) ||
                g.tags.any((t) => t.toLowerCase().contains(ql)) ||
                (g.category ?? '').toLowerCase().contains(ql) ||
                (g.url ?? '').toLowerCase().contains(ql),
          )
          .toList();
      // ignore: avoid_print
      print('DEBUG: after filter, ${guides.length} guides match "$query"');
    }

    return guides;
  }

  Future<Guide?> fetchGuideById(String id) async {
    final doc = await _col.doc(id).get();
    if (doc.exists) {
      return Guide.fromMap(doc.id, doc.data() as Map<String, dynamic>);
    }
    // Local fallback for curated items
    final local = kLocalLearningResources.firstWhere(
      (m) => m['id'] == id,
      orElse: () => {},
    );
    if (local.isNotEmpty) {
      return Guide.fromMap(id, Map<String, dynamic>.from(local));
    }
    return null;
  }
}

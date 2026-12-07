import 'package:flutter/material.dart';

import 'buyer_design.dart';

typedef BuyerFeedPost = (String, String, String);

class BuyerFeedSearch extends StatefulWidget {
  const BuyerFeedSearch({super.key, required this.posts});

  final List<BuyerFeedPost> posts;

  @override
  State<BuyerFeedSearch> createState() => _BuyerFeedSearchState();
}

class _BuyerFeedSearchState extends State<BuyerFeedSearch> {
  static const _tags = {
    '#MLBB': 'Mobile Legends',
    '#RoVThailand': 'RoV',
    '#FreeFire': 'Free Fire',
    '#PUBGMobile': 'PUBG Mobile',
  };
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _search.addListener(_update);
  }

  void _update() => setState(() {});

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _normalize(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[\s#]+'), '');

  @override
  Widget build(BuildContext context) {
    final input = _search.text.trim();
    final normalized = _normalize(input);
    final alias = _tags.entries
        .where((entry) => _normalize(entry.key) == normalized)
        .firstOrNull
        ?.value;
    final query = alias == null ? normalized : _normalize(alias);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'ค้นหาโพสต์และชุมชน',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'ปิดค้นหา',
                    onPressed: () => Navigator.pop(context),
                    icon: buyerIcon('close', const Color(0xffcbd5e1), 16),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _search,
                style: const TextStyle(color: Colors.white),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Colors.white10,
                  hintText: 'ค้นหาเกม, แฮชแท็ก, ผู้เล่น...',
                  hintStyle: const TextStyle(
                    color: Color(0xff94a3b8),
                    fontSize: 12,
                  ),
                  prefixIcon: Center(
                    widthFactor: 1,
                    child: buyerIcon(
                      'feed_search',
                      const Color(0xff94a3b8),
                      16,
                    ),
                  ),
                  border: const OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final tag in _tags.keys)
                    ActionChip(
                      onPressed: () => _search.text = tag,
                      label: Text(tag),
                      labelStyle: const TextStyle(
                        color: Color(0xffcbd5e1),
                        fontSize: 12,
                      ),
                      backgroundColor: normalized == _normalize(tag)
                          ? const Color(0xff1b3769)
                          : Colors.white10,
                      shape: const StadiumBorder(),
                      side: const BorderSide(color: Colors.white10),
                    ),
                ],
              ),
              if (query.isNotEmpty) ...[
                const SizedBox(height: 8),
                ..._results(query),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _results(String query) {
    final matches = widget.posts.indexed.where((entry) {
      final (author, game, caption) = entry.$2;
      return [
        author,
        game,
        caption,
      ].any((part) => _normalize(part).contains(query));
    });
    if (matches.isEmpty) {
      return [
        const Text(
          'ไม่พบโพสต์ในข้อมูลตัวอย่าง',
          style: TextStyle(color: Colors.white70),
        ),
      ];
    }
    return [
      for (final (index, (author, game, caption)) in matches)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            '$game · $author',
            style: const TextStyle(color: Colors.white),
          ),
          subtitle: Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white70),
          ),
          onTap: () => Navigator.pop(context, index),
        ),
    ];
  }
}

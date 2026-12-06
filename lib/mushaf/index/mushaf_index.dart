import 'package:flutter/material.dart';

import '../mushaf_location.dart';
import 'index_results.dart';
import 'mushaf_index_data.dart';

class MushafIndex extends StatelessWidget {
  const MushafIndex({
    super.key,
    required this.location,
    required this.initialTab,
  });

  final MushafLocation location;
  final MushafIndexTab initialTab;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: DefaultTabController(
        length: MushafIndexTab.values.length,
        initialIndex: initialTab.index,
        child: Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            leading: IconButton(
              tooltip: 'العودة إلى المصحف',
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: const Text('فهرس المصحف'),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(56),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: TabBar(
                  labelPadding: EdgeInsets.zero,
                  indicatorSize: TabBarIndicatorSize.label,
                  dividerColor: Colors.transparent,
                  tabs: [
                    for (final tab in MushafIndexTab.values)
                      Tab(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(tab.label),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          body: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: TabBarView(
                  children: [
                    for (final tab in MushafIndexTab.values)
                      IndexResults(
                        tab: tab,
                        current: tab.currentNumber(location),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

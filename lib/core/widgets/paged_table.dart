import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/formatters.dart';

/// Tableau des maquettes ordinateur : en-tête gris, lignes de 52 px et
/// pagination de huit éléments.
class PagedTable<T> extends StatefulWidget {
  const PagedTable({
    required this.items,
    required this.columns,
    required this.cells,
    required this.noun,
    this.onTap,
    this.footer,
    super.key,
  });

  final List<T> items;

  /// Libellé et largeur relative de chaque colonne.
  final List<(String, int)> columns;
  final List<Widget> Function(T item) cells;

  /// Nom au singulier, par exemple « produit ».
  final String noun;
  final ValueChanged<T>? onTap;

  /// Remplace « 1–8 sur 86 produits ».
  final String? footer;

  @override
  State<PagedTable<T>> createState() => _PagedTableState<T>();
}

class _PagedTableState<T> extends State<PagedTable<T>> {
  static const _pageSize = 8;

  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final total = widget.items.length;
    if (total == 0) return const SizedBox.shrink();
    final pages = (total / _pageSize).ceil();
    final page = _page.clamp(0, pages - 1);
    final start = page * _pageSize;
    final visible = widget.items.skip(start).take(_pageSize).toList();
    final onTap = widget.onTap;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 44,
          color: AppColors.background,
          child: _row([
            for (final (label, _) in widget.columns)
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ]),
        ),
        for (final item in visible)
          InkWell(
            onTap: onTap == null ? null : () => onTap(item),
            child: Container(
              height: 52,
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.border)),
              ),
              child: _row(widget.cells(item)),
            ),
          ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Text(
                widget.footer ??
                    '${start + 1}–${start + visible.length} sur ${formatCount(total, widget.noun)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            _pagination(page, pages),
          ],
        ),
      ],
    );
  }

  Widget _row(List<Widget> cells) => Row(
    children: [
      for (final (index, cell) in cells.indexed)
        Expanded(
          flex: widget.columns[index].$2,
          child: Padding(padding: const EdgeInsets.only(right: 8), child: cell),
        ),
    ],
  );

  Widget _pagination(int page, int pages) {
    // Premières pages, pages voisines et dernière page.
    final shown = {
      for (var i = 0; i < pages; i++)
        if (i == pages - 1 ||
            (i - page).abs() <= 1 ||
            (page < 2 && i < 3) ||
            i == 0)
          i,
    }.toList();
    Widget button(String label, int? target, {bool current = false}) =>
        TextButton(
          style: TextButton.styleFrom(
            minimumSize: const Size(26, 40),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: target == null
              ? null
              : () => setState(() => _page = target),
          child: Text(
            label,
            style: TextStyle(
              color: target == null && !current
                  ? AppColors.muted
                  : AppColors.primary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              decoration: current ? TextDecoration.underline : null,
            ),
          ),
        );
    return Container(
      width: 350,
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          button('←', page > 0 ? page - 1 : null),
          for (final (index, item) in shown.indexed) ...[
            if (index > 0 && item - shown[index - 1] > 1) button('…', null),
            button(
              '${item + 1}',
              item == page ? null : item,
              current: item == page,
            ),
          ],
          button('→', page < pages - 1 ? page + 1 : null),
        ],
      ),
    );
  }
}

class TableText extends StatelessWidget {
  const TableText(this.value, {this.color, this.weight, super.key});

  final String value;
  final Color? color;
  final FontWeight? weight;

  @override
  Widget build(BuildContext context) => Text(
    value,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      color: color ?? AppColors.text,
      fontSize: 14,
      fontWeight: weight,
    ),
  );
}

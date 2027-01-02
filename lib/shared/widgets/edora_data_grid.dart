import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/edora_colors.dart';

class GridColumn<T> {
  const GridColumn({
    required this.label,
    required this.value,
    this.cell,
    this.width = 160,
    this.numeric = false,
    this.sortValue,
    this.flex = 0,
  });

  final String label;
  final String Function(T row) value;
  final Widget Function(T row)? cell;

  /// Width of a fixed column, and the least width of an expanding one.
  final double width;
  final bool numeric;

  /// When provided the column becomes sortable.
  final Comparable<Object?> Function(T row)? sortValue;

  /// >0 makes the column expand in the available width (desktop tables).
  final int flex;
}

/// Data grid matching the approved design's table treatment: slate header,
/// zebra-free rows with hairline dividers, hover highlight and a card layout on
/// narrow screens. Sorting is client-side over [GridColumn.sortValue].
class EdoraDataGrid<T> extends StatefulWidget {
  const EdoraDataGrid({
    super.key,
    required this.columns,
    required this.rows,
    this.onTap,
    this.rowActions,
    this.dense = false,
    this.emptyMessage,
    this.actionsWidth = 100,
  });

  final List<GridColumn<T>> columns;
  final List<T> rows;
  final void Function(T row)? onTap;
  final List<Widget> Function(T row)? rowActions;
  final bool dense;
  final String? emptyMessage;

  /// Room kept for [rowActions]; 100 fits two icon buttons, also at their larger touch size.
  final double actionsWidth;

  @override
  State<EdoraDataGrid<T>> createState() => _EdoraDataGridState<T>();
}

class _EdoraDataGridState<T> extends State<EdoraDataGrid<T>> {
  int? _sortIndex;
  bool _ascending = true;

  static const double _sidePadding = 10;
  final ScrollController _horizontal = ScrollController();
  final ScrollController _vertical = ScrollController();

  @override
  void dispose() {
    _horizontal.dispose();
    _vertical.dispose();
    super.dispose();
  }

  List<T> get _sortedRows {
    final index = _sortIndex;
    if (index == null) return widget.rows;
    final column = widget.columns[index];
    final comparator = column.sortValue;
    if (comparator == null) return widget.rows;
    final rows = <T>[...widget.rows]
      ..sort((a, b) {
        final result = comparator(a).compareTo(comparator(b));
        return _ascending ? result : -result;
      });
    return rows;
  }

  void _toggleSort(int index) {
    setState(() {
      if (_sortIndex == index) {
        _ascending = !_ascending;
      } else {
        _sortIndex = index;
        _ascending = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final rows = _sortedRows;
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Center(
          child: Text(
            widget.emptyMessage ?? context.tr('students.empty'),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: tokens.mutedText),
          ),
        ),
      );
    }

    final isNarrow = MediaQuery.sizeOf(context).width < 720;
    if (isNarrow) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final cards = <Widget>[
            for (final row in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: tokens.surface,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: widget.onTap == null ? null : () => widget.onTap!(row),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: tokens.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(child: _cellWidget(widget.columns.first, row, isPrimary: true)),
                              if (widget.rowActions != null) ...widget.rowActions!(row),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 14,
                            runSpacing: 4,
                            children: <Widget>[
                              for (final column in widget.columns.skip(1))
                                InkWell(
                                  onTap: widget.onTap == null ? null : () => widget.onTap!(row),
                                  child: SizedBox(
                                    width: 140,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          column.label,
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelSmall
                                              ?.copyWith(color: tokens.mutedText, fontSize: 10),
                                        ),
                                        _cellWidget(column, row),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ];
          if (constraints.hasBoundedHeight) {
            return ListView(children: cards);
          }
          return Column(children: cards);
        },
      );
    }

    // Columns can only share the spare width when the table itself has a known
    // width, so the header and the rows sit together in one sideways scroller
    // that is never narrower than the columns need.
    return LayoutBuilder(
      builder: (context, constraints) {
        final needed = _minTableWidth;
        final width = constraints.hasBoundedWidth ? math.max(constraints.maxWidth, needed) : needed;
        final bounded = constraints.hasBoundedHeight;
        final list = ListView.builder(
          controller: bounded ? _vertical : null,
          shrinkWrap: true,
          physics: bounded ? null : const NeverScrollableScrollPhysics(),
          itemCount: rows.length,
          itemBuilder: (context, index) => _dataRow(rows[index]),
        );
        return Scrollbar(
          controller: _horizontal,
          // A mouse cannot drag the table, so show that there is more to the side.
          thumbVisibility: constraints.hasBoundedWidth && needed > constraints.maxWidth,
          child: SingleChildScrollView(
            controller: _horizontal,
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: width,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _headerRow(),
                  const SizedBox(height: 2),
                  if (bounded) Flexible(child: Scrollbar(controller: _vertical, child: list)) else list,
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  double get _minTableWidth {
    var width = 2 * _sidePadding;
    for (final column in widget.columns) {
      width += column.width;
    }
    if (widget.rowActions != null) width += widget.actionsWidth;
    return width;
  }

  /// Puts [child] in the column's share of the table, the same for the header
  /// and every row so that they line up.
  Widget _slot(GridColumn<T> column, Widget child) => column.flex > 0
      ? Expanded(flex: column.flex, child: child)
      : SizedBox(width: column.width, child: child);

  Widget _headerRow() {
    return Container(
      decoration: BoxDecoration(color: context.tokens.tableHeader, borderRadius: BorderRadius.circular(8)),
      padding: EdgeInsets.symmetric(horizontal: _sidePadding, vertical: widget.dense ? 8 : 10),
      child: Row(
        children: <Widget>[
          for (var i = 0; i < widget.columns.length; i++) _slot(widget.columns[i], _headerCell(i, widget.columns[i])),
          if (widget.rowActions != null) SizedBox(width: widget.actionsWidth),
        ],
      ),
    );
  }

  Widget _dataRow(T row) {
    final tokens = context.tokens;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: widget.onTap == null ? null : () => widget.onTap!(row),
        hoverColor: tokens.surfaceAlt,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: _sidePadding, vertical: widget.dense ? 8 : 11),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: tokens.border, width: 0.7)),
          ),
          child: Row(
            children: <Widget>[
              for (final column in widget.columns) _slot(column, _cellWidget(column, row)),
              if (widget.rowActions != null)
                SizedBox(
                  width: widget.actionsWidth,
                  child: Row(mainAxisAlignment: MainAxisAlignment.end, children: widget.rowActions!(row)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _headerCell(int index, GridColumn<T> column) {
    final sortable = column.sortValue != null;
    final active = _sortIndex == index;
    return InkWell(
      onTap: sortable ? () => _toggleSort(index) : null,
      child: Row(
        mainAxisAlignment: column.numeric ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: <Widget>[
          Flexible(
            child: Text(
              column.label,
              textAlign: column.numeric ? TextAlign.right : TextAlign.left,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: context.tokens.mutedText,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
          if (sortable)
            Icon(
              active ? (_ascending ? Icons.arrow_upward : Icons.arrow_downward) : Icons.unfold_more,
              size: 13,
              color: active ? EdoraColors.secondary : context.tokens.mutedText.withValues(alpha: 0.6),
            ),
        ],
      ),
    );
  }

  Widget _cellWidget(GridColumn<T> column, T row, {bool isPrimary = false}) {
    final built = column.cell?.call(row) ??
        Text(
          column.value(row),
          textAlign: column.numeric ? TextAlign.right : TextAlign.left,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: isPrimary
              ? Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)
              : Theme.of(context).textTheme.bodyMedium,
        );
    return Align(
      alignment: column.numeric ? Alignment.centerRight : Alignment.centerLeft,
      child: built,
    );
  }
}

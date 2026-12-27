import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/chart_constants.dart';
import '../../constants/math_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/pulse_event.dart';

/// Collapsible table showing timing details for every detected Morse pulse.
class PulseTimingTable extends StatelessWidget {
  /// Creates a [PulseTimingTable].
  const PulseTimingTable({super.key, required this.pulses});

  /// Ordered list of classified Morse pulses.
  final List<PulseEvent> pulses;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      child: ExpansionTile(
        leading: Icon(
          Icons.table_chart_outlined,
          size: AppConstants.iconSizeMd,
          color: theme.colorScheme.primary,
        ),
        title: Text(
          '${UiStrings.pulseTableHeader}${UiStrings.openParen}${pulses.length}${UiStrings.closeParen}',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        children: <Widget>[
          ConstrainedBox(
            constraints: const BoxConstraints(
              maxHeight: AppConstants.pulseTableMaxHeight,
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.vertical,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: const <DataColumn>[
                    DataColumn(label: Text(UiStrings.colIndex)),
                    DataColumn(label: Text(UiStrings.colStart)),
                    DataColumn(label: Text(UiStrings.colEnd)),
                    DataColumn(label: Text(UiStrings.colDuration)),
                    DataColumn(label: Text(UiStrings.colGap)),
                    DataColumn(label: Text(UiStrings.colSymbol)),
                    DataColumn(label: Text(UiStrings.colGroup)),
                  ],
                  rows: pulses.map((PulseEvent pulse) {
                    final Color symbolColor = pulse.isDash
                        ? const Color(ChartConstants.colorAccentRed)
                        : const Color(ChartConstants.colorAccentAmber);
                    return DataRow(
                      cells: <DataCell>[
                        DataCell(
                          Text(
                            '${UiStrings.hashPrefix}${pulse.index + MathConstants.intOne}',
                          ),
                        ),
                        DataCell(
                          Text(
                            pulse.startSec
                                .toStringAsFixed(MathConstants.decimalsThree),
                          ),
                        ),
                        DataCell(
                          Text(
                            pulse.endSec
                                .toStringAsFixed(MathConstants.decimalsThree),
                          ),
                        ),
                        DataCell(
                          Text(
                            pulse.durationMs
                                .toStringAsFixed(MathConstants.decimalsOne),
                          ),
                        ),
                        DataCell(
                          Text(
                            pulse.gapBeforeMs
                                .toStringAsFixed(MathConstants.decimalsOne),
                          ),
                        ),
                        DataCell(
                          Text(
                            pulse.symbol,
                            style: TextStyle(
                              color: symbolColor,
                              fontWeight: FontWeight.w700,
                              fontFamily: AppConstants.monospaceFontFamily,
                              fontSize: AppConstants.fontSizeLg,
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            (pulse.groupIndex + MathConstants.intOne).toString(),
                          ),
                        ),
                      ],
                    );
                  }).toList(growable: false),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

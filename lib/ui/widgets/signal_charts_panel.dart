import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/chart_constants.dart';
import '../../constants/math_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/morse_block_result.dart';
import '../../models/pulse_event.dart';
import '../../services/audio/audio_playback_service.dart';
import '../theme/app_l10n.dart';
import 'envelope_painter.dart';
import 'spectrogram_painter.dart';
import 'waveform_painter.dart';

/// Synchronized 3-panel signal visualization card with hover inspection and
/// dual audio playback controls (surrounding original & isolated Morse audio).
class SignalChartsPanel extends StatefulWidget {
  /// Creates a [SignalChartsPanel].
  const SignalChartsPanel({
    super.key,
    required this.block,
    required this.playbackSnapshot,
    required this.onPlaySurrounding,
    required this.onPlayIsolated,
    required this.onStopAudio,
    required this.onExportIsolatedWav,
    this.onSeek,
    this.isBusy = false,
    this.isRangeFiltered = false,
    this.onReanalyzeRange,
    this.onResetFullTrack,
  });

  /// Extracted Morse block result containing plot arrays and detected pulses.
  final MorseBlockResult block;

  /// Current audio playback state and playhead position.
  final PlaybackSnapshot playbackSnapshot;

  /// Plays the original surrounding waveform WAV clip.
  final VoidCallback onPlaySurrounding;

  /// Plays the bandpass-isolated Morse WAV clip.
  final VoidCallback onPlayIsolated;

  /// Stops active playback.
  final VoidCallback onStopAudio;

  /// Exports the isolated Morse WAV clip to user-selected storage.
  final VoidCallback onExportIsolatedWav;

  /// Optional callback seeking active playback to a track timestamp in seconds.
  final ValueChanged<double>? onSeek;

  /// Whether DSP analysis is currently running.
  final bool isBusy;

  /// Whether the displayed block is currently restricted to a sub-range.
  final bool isRangeFiltered;

  /// Invoked when the user triggers re-analysis on a dragged chart range.
  final void Function(double startSec, double endSec)? onReanalyzeRange;

  /// Invoked when the user restores full-track analysis.
  final VoidCallback? onResetFullTrack;

  @override
  State<SignalChartsPanel> createState() => _SignalChartsPanelState();
}

class _SignalChartsPanelState extends State<SignalChartsPanel> {
  bool _showSpectrogram = true;
  bool _showPulseLabels = true;
  double? _hoverTimeSec;
  double? _rangeStartSec;
  double? _rangeEndSec;

  ({double startSec, double endSec})? get _selectedRange {
    final double? a = _rangeStartSec;
    final double? b = _rangeEndSec;
    if (a == null || b == null) {
      return null;
    }
    final double start = math.min(a, b);
    final double end = math.max(a, b);
    if (end - start < AppConstants.minTimelineRangeSec) {
      return null;
    }
    return (startSec: start, endSec: end);
  }

  @override
  void didUpdateWidget(covariant SignalChartsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.block != widget.block) {
      _rangeStartSec = null;
      _rangeEndSec = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final MorseBlockResult result = widget.block;
    final double? playheadSec = widget.playbackSnapshot.isPlaying
        ? result.plotData.windowStartSec +
            widget.playbackSnapshot.positionSeconds
        : null;
    final PulseEvent? hoveredPulse = _findHoveredPulse();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.spacingMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  Icons.graphic_eq,
                  size: AppConstants.iconSizeMd,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: AppConstants.spacingXs),
                Expanded(
                  child: Text(
                    UiStrings.signalChartsHeader,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppConstants.spacingXs),
            Wrap(
              spacing: AppConstants.spacingXs,
              runSpacing: AppConstants.spacingXxs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                FilterChip(
                  label: const Text(UiStrings.showSpectrogramToggle),
                  selected: _showSpectrogram,
                  onSelected: (bool value) {
                    setState(() {
                      _showSpectrogram = value;
                    });
                  },
                ),
                FilterChip(
                  label: const Text(UiStrings.showPulseLabelsToggle),
                  selected: _showPulseLabels,
                  onSelected: (bool value) {
                    setState(() {
                      _showPulseLabels = value;
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: AppConstants.spacingSm),
            _buildPlaybackBar(theme),
            const SizedBox(height: AppConstants.spacingSm),
            _buildLegendRow(theme, hoveredPulse),
            _buildRangeControls(context, theme),
            const SizedBox(height: AppConstants.spacingXs),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppConstants.radiusSm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _buildInteractiveCanvas(
                    height: ChartConstants.waveformPanelHeight,
                    basePainter: WaveformPainter(plotData: result.plotData),
                    playheadSec: playheadSec,
                  ),
                  if (_showSpectrogram) ...<Widget>[
                    const SizedBox(height: AppConstants.borderWidthThin),
                    _buildInteractiveCanvas(
                      height: ChartConstants.spectrogramPanelHeight,
                      basePainter: SpectrogramPainter(
                        plotData: result.plotData,
                        carrierFrequencyHz: result.carrierFrequencyHz,
                      ),
                      playheadSec: playheadSec,
                    ),
                  ],
                  const SizedBox(height: AppConstants.borderWidthThin),
                  _buildInteractiveCanvas(
                    height: ChartConstants.envelopePanelHeight,
                    basePainter: EnvelopePainter(
                      plotData: result.plotData,
                      pulses: result.pulses,
                      showPulseLabels: _showPulseLabels,
                    ),
                    playheadSec: playheadSec,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaybackBar(ThemeData theme) {
    final PlaybackSnapshot snap = widget.playbackSnapshot;
    final bool isPlayingSurrounding =
        snap.isPlaying && snap.activeTrack == PlaybackTrack.surrounding;
    final bool isPlayingIsolated =
        snap.isPlaying && snap.activeTrack == PlaybackTrack.isolated;

    return Wrap(
      spacing: AppConstants.spacingXs,
      runSpacing: AppConstants.spacingXs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        FilledButton.tonalIcon(
          onPressed: isPlayingSurrounding
              ? widget.onStopAudio
              : widget.onPlaySurrounding,
          icon: Icon(
            isPlayingSurrounding ? Icons.stop : Icons.play_arrow,
            size: AppConstants.iconSizeSm,
          ),
          label: Text(
            isPlayingSurrounding
                ? UiStrings.stopAudioButton
                : UiStrings.playSurroundingButton,
          ),
        ),
        FilledButton.tonalIcon(
          onPressed:
              isPlayingIsolated ? widget.onStopAudio : widget.onPlayIsolated,
          icon: Icon(
            isPlayingIsolated ? Icons.stop : Icons.hearing,
            size: AppConstants.iconSizeSm,
          ),
          label: Text(
            isPlayingIsolated
                ? UiStrings.stopAudioButton
                : UiStrings.playIsolatedButton,
          ),
        ),
        OutlinedButton.icon(
          onPressed: widget.onExportIsolatedWav,
          icon: const Icon(Icons.download, size: AppConstants.iconSizeSm),
          label: const Text(UiStrings.exportWavTooltip),
        ),
      ],
    );
  }

  Widget _buildLegendRow(ThemeData theme, PulseEvent? hoveredPulse) {
    return Wrap(
      spacing: AppConstants.spacingMd,
      runSpacing: AppConstants.spacingXxs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        const _LegendSwatch(
          color: Color(ChartConstants.colorWaveformRegionBorder),
          label: UiStrings.legendDetectedRegion,
        ),
        const _LegendSwatch(
          color: Color(ChartConstants.colorAccentAmber),
          label: UiStrings.legendDot,
        ),
        const _LegendSwatch(
          color: Color(ChartConstants.colorAccentRed),
          label: UiStrings.legendDash,
        ),
        if (_hoverTimeSec != null)
          Text(
            _formatHoverReadout(_hoverTimeSec!, hoveredPulse),
            style: theme.textTheme.bodySmall?.copyWith(
              fontFamily: AppConstants.monospaceFontFamily,
              color: theme.colorScheme.primary,
            ),
          ),
      ],
    );
  }

  Widget _buildRangeControls(BuildContext context, ThemeData theme) {
    final ({double startSec, double endSec})? range = _selectedRange;
    final bool canEdit = !widget.isBusy;
    if (range == null && !widget.isRangeFiltered) {
      if (widget.onReanalyzeRange == null) {
        return const SizedBox.shrink();
      }
      return Padding(
        padding: const EdgeInsets.only(top: AppConstants.spacingXxs),
        child: Text(
          context.tr(UiStrings.chartDragRangeHint),
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurface
                .withValues(alpha: AppConstants.opacityMuted),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: AppConstants.spacingXs),
      child: Wrap(
        spacing: AppConstants.spacingXs,
        runSpacing: AppConstants.spacingXxs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          if (range != null) ...<Widget>[
            Chip(
              visualDensity: VisualDensity.compact,
              avatar: const Icon(
                Icons.timelapse,
                size: AppConstants.iconSizeSm,
              ),
              label: Text(
                '${range.startSec.toStringAsFixed(MathConstants.decimalsTwo)}${UiStrings.blockTimeRangeSeparator}${range.endSec.toStringAsFixed(MathConstants.decimalsTwo)}${UiStrings.unitSecondsCompact}',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontFamily: AppConstants.monospaceFontFamily,
                ),
              ),
              onDeleted: canEdit
                  ? () {
                      setState(() {
                        _rangeStartSec = null;
                        _rangeEndSec = null;
                      });
                    }
                  : null,
              deleteButtonTooltipMessage:
                  context.tr(UiStrings.clearRangeTooltip),
            ),
            FilledButton.tonalIcon(
              onPressed: canEdit && widget.onReanalyzeRange != null
                  ? () => widget.onReanalyzeRange!(
                        range.startSec,
                        range.endSec,
                      )
                  : null,
              icon: const Icon(
                Icons.analytics_outlined,
                size: AppConstants.iconSizeSm,
              ),
              label: Text(context.tr(UiStrings.reanalyzeRangeButton)),
            ),
          ],
          if (widget.isRangeFiltered && widget.onResetFullTrack != null)
            OutlinedButton.icon(
              onPressed: canEdit ? widget.onResetFullTrack : null,
              icon: const Icon(
                Icons.zoom_out_map,
                size: AppConstants.iconSizeSm,
              ),
              label: Text(context.tr(UiStrings.resetFullTrackButton)),
            ),
        ],
      ),
    );
  }

  double _dxToClampedTime(double dx, Size size) {
    final Rect rect = ChartDrawingUtils.plotRect(size);
    final double clampedDx = dx.clamp(rect.left, rect.right);
    return ChartDrawingUtils.xToTime(clampedDx, widget.block.plotData, size) ??
        widget.block.plotData.windowStartSec;
  }

  Widget _buildInteractiveCanvas({
    required double height,
    required CustomPainter basePainter,
    required double? playheadSec,
  }) {
    final bool canDragRange =
        !widget.isBusy && widget.onReanalyzeRange != null;
    final ({double startSec, double endSec})? activeRange = _selectedRange;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Size canvasSize = Size(constraints.maxWidth, height);
        return MouseRegion(
          cursor: canDragRange
              ? SystemMouseCursors.precise
              : SystemMouseCursors.basic,
          onHover: (PointerHoverEvent event) {
            _updateHover(event.localPosition.dx, canvasSize);
          },
          onExit: (_) {
            setState(() {
              _hoverTimeSec = null;
            });
          },
          child: GestureDetector(
            onTapDown: (TapDownDetails details) {
              _updateHover(details.localPosition.dx, canvasSize);
              if (widget.onSeek != null && widget.playbackSnapshot.isPlaying) {
                final double? targetSec = ChartDrawingUtils.xToTime(
                  details.localPosition.dx,
                  widget.block.plotData,
                  canvasSize,
                );
                if (targetSec != null) {
                  widget.onSeek!(
                    targetSec - widget.block.plotData.windowStartSec,
                  );
                }
              }
            },
            onHorizontalDragStart: canDragRange
                ? (DragStartDetails details) {
                    final double t = _dxToClampedTime(
                      details.localPosition.dx,
                      canvasSize,
                    );
                    setState(() {
                      _hoverTimeSec = t;
                      _rangeStartSec = t;
                      _rangeEndSec = t;
                    });
                  }
                : null,
            onHorizontalDragUpdate: (DragUpdateDetails details) {
              if (canDragRange) {
                final double t = _dxToClampedTime(
                  details.localPosition.dx,
                  canvasSize,
                );
                setState(() {
                  _hoverTimeSec = t;
                  _rangeEndSec = t;
                });
              } else {
                _updateHover(details.localPosition.dx, canvasSize);
              }
            },
            onHorizontalDragEnd: canDragRange
                ? (_) {
                    if (_selectedRange == null) {
                      setState(() {
                        _rangeStartSec = null;
                        _rangeEndSec = null;
                      });
                    }
                  }
                : null,
            child: Stack(
              children: <Widget>[
                // Cache the static signal/spectrogram canvas independently from
                // high-frequency playhead and crosshair overlays.
                RepaintBoundary(
                  child: CustomPaint(
                    size: canvasSize,
                    painter: basePainter,
                  ),
                ),
                CustomPaint(
                  size: canvasSize,
                  painter: ChartOverlayPainter(
                    plotData: widget.block.plotData,
                    playheadSec: playheadSec,
                    hoverTimeSec: _hoverTimeSec,
                    rangeStartSec: activeRange?.startSec ??
                        (_rangeStartSec != null && _rangeEndSec != null
                            ? math.min(_rangeStartSec!, _rangeEndSec!)
                            : null),
                    rangeEndSec: activeRange?.endSec ??
                        (_rangeStartSec != null && _rangeEndSec != null
                            ? math.max(_rangeStartSec!, _rangeEndSec!)
                            : null),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _updateHover(double dx, Size size) {
    final double? timeSec =
        ChartDrawingUtils.xToTime(dx, widget.block.plotData, size);
    if (timeSec != _hoverTimeSec) {
      setState(() {
        _hoverTimeSec = timeSec;
      });
    }
  }

  PulseEvent? _findHoveredPulse() {
    final double? t = _hoverTimeSec;
    if (t == null) {
      return null;
    }
    for (final PulseEvent pulse in widget.block.pulses) {
      if (t >= pulse.startSec && t <= pulse.endSec) {
        return pulse;
      }
    }
    return null;
  }

  String _formatHoverReadout(double timeSec, PulseEvent? pulse) {
    final StringBuffer buffer = StringBuffer()
      ..write(UiStrings.hoverTimePrefix)
      ..write(timeSec.toStringAsFixed(MathConstants.decimalsThree))
      ..write(UiStrings.unitSecondsCompact);
    if (pulse != null) {
      buffer
        ..write(UiStrings.hoverPulsePrefix)
        ..write(pulse.index + MathConstants.intOne)
        ..write(UiStrings.space)
        ..write(pulse.symbol)
        ..write(UiStrings.openParen)
        ..write(pulse.durationMs.toStringAsFixed(MathConstants.decimalsOne))
        ..write(UiStrings.unitMilliseconds)
        ..write(UiStrings.closeParen);
    }
    return buffer.toString();
  }
}

class _LegendSwatch extends StatelessWidget {
  const _LegendSwatch({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: AppConstants.spacingSm,
          height: AppConstants.spacingSm,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(AppConstants.spacingXxs),
          ),
        ),
        const SizedBox(width: AppConstants.spacingXxs),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

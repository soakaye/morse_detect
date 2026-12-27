import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_constants.dart';
import '../../constants/chart_constants.dart';
import '../../constants/math_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/morse_block_result.dart';
import '../../models/pulse_event.dart';
import '../../services/audio/audio_playback_service.dart';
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

  @override
  State<SignalChartsPanel> createState() => _SignalChartsPanelState();
}

class _SignalChartsPanelState extends State<SignalChartsPanel> {
  bool _showSpectrogram = true;
  bool _showPulseLabels = true;
  double? _hoverTimeSec;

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

  Widget _buildInteractiveCanvas({
    required double height,
    required CustomPainter basePainter,
    required double? playheadSec,
  }) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Size canvasSize = Size(constraints.maxWidth, height);
        return MouseRegion(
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
            onHorizontalDragUpdate: (DragUpdateDetails details) {
              _updateHover(details.localPosition.dx, canvasSize);
            },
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

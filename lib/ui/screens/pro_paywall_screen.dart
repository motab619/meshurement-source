// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';

import '../../demo/demo_mode.dart';
import '../../providers.dart';
import '../../services/live_activity_service.dart';
import '../../services/pro_entitlement.dart';
import '../../utils/constants.dart';
import '../panel/panel.dart';
import '../panel_screens/guided/panel_text_key.dart';
import '../../utils/app_info.dart';
import '../layout/window_class.dart';

const privacyPolicyUrl = 'https://${AppInfo.website}/privacy';
const termsOfUseUrl =
    'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/';
const manageSubscriptionsUrl = 'https://apps.apple.com/account/subscriptions';

/// Google Play equivalents (Android). The manage link names the
/// subscription and app, so Play opens that subscription's own page.
const playTermsUrl = 'https://play.google.com/about/play-terms/';
const playManageSubscriptionsUrl =
    'https://play.google.com/store/account/subscriptions'
    '?sku=${ProProductIds.playYearly}'
    '&package=${ProProductIds.playPackageName}';

bool _onPlay(ProStatus s) => s.store == ProStoreKind.googlePlay;

/// Opens the Pro screen. [feature] is the gated action that triggered it
/// (null from About). Resolves to true if the user is Pro when it closes.
Future<bool> showProPaywall(BuildContext context, {ProFeature? feature}) async {
  await Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => ProPaywallScreen(feature: feature)),
  );
  if (!context.mounted) return false;
  return ProviderScope.containerOf(context).read(proEntitlementProvider).isPro;
}

/// Wraps a gated "create" action. [builder] gets whether the feature is
/// unlocked and an [onTap]-ready callback that runs [onUnlocked] when Pro,
/// or shows the paywall (then runs it if the purchase went through).
///
/// ```dart
/// ProGate(
///   feature: ProFeature.coverageReport,
///   onUnlocked: _createReport,
///   builder: (context, unlocked, activate) => FilledButton(
///     onPressed: activate,
///     child: Text(unlocked ? 'Create report' : 'Create report (Pro)'),
///   ),
/// )
/// ```
class ProGate extends ConsumerWidget {
  const ProGate({
    super.key,
    required this.feature,
    required this.onUnlocked,
    required this.builder,
    this.freeAllowed = false,
  });

  final ProFeature feature;

  /// Free users may do this one too (e.g. the first two hardware
  /// profiles): then it runs without the paywall.
  final bool freeAllowed;
  final VoidCallback onUnlocked;
  final Widget Function(
      BuildContext context, bool unlocked, VoidCallback activate) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(proEntitlementProvider);
    final unlocked =
        freeAllowed || (ref.watch(isProProvider).value ?? service.isPro);
    return builder(context, unlocked, () async {
      if (freeAllowed ||
          service.canCreate(feature) ||
          await showProPaywall(context, feature: feature)) {
        onUnlocked();
      }
    });
  }
}

class ProPaywallScreen extends ConsumerStatefulWidget {
  const ProPaywallScreen({super.key, this.feature});

  final ProFeature? feature;

  @override
  ConsumerState<ProPaywallScreen> createState() => _ProPaywallScreenState();
}

class _ProPaywallScreenState extends ConsumerState<ProPaywallScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(proEntitlementProvider).loadProducts());
  }

  Future<void> _open(String url) =>
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(proEntitlementProvider);
    final status = ref.watch(proStatusProvider).value ?? service.status;

    final c = PanelColors.of(context);
    final linkStyle = TextButton.styleFrom(
      foregroundColor: c.display,
      minimumSize: const Size(48, 48),
    );
    return Scaffold(
      appBar: AppBar(title: const Text(AppInfo.proName)),
      body: WideColumn(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            PanelSurface(
              headerLeft: AppInfo.proName,
              headerRight: status.isPro
                  ? 'Active'
                  : widget.feature == null
                      ? 'Plans'
                      : 'Needs Pro',
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: panelGutter),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (status.isPro) ...[
                      _ActiveCard(
                          status: status,
                          // Reached from a Pro feature: a plain way back to
                          // it (field test 2026-11-25: after the purchase
                          // the paywall stayed with no button, "I'm
                          // stuck").
                          onContinue: widget.feature == null
                              ? null
                              : () => Navigator.of(context).maybePop(),
                          onManage: () => _open(_onPlay(status)
                              ? playManageSubscriptionsUrl
                              : manageSubscriptionsUrl)),
                      const SizedBox(height: 20),
                      const _FeatureList(),
                    ] else ...[
                      // What was tapped, then the plan and its button, then
                      // what Pro includes: price and trial without
                      // scrolling.
                      if (widget.feature != null) ...[
                        Text('This needs Pro: ${widget.feature!.title}.',
                            key: const ValueKey('paywall-feature'),
                            style: PanelText.body(context, color: c.legend)
                                .copyWith(
                                    fontSize: 19,
                                    height: 1.3,
                                    fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                      ],
                      Text(
                        '${AppInfo.displayName} stays free: mapping, pings, '
                        'charts, coverage layers and export all work without '
                        'Pro.',
                        style: PanelText.body(context).copyWith(fontSize: 14),
                      ),
                      const SizedBox(height: 14),
                      if (status.error != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: PanelNote(
                              kind: PanelNoteKind.caution,
                              title: 'Store',
                              text: status.error!),
                        ),
                      if (!status.productsLoaded)
                        const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (status.yearly != null)
                        _PlanCard(
                          key: const Key('plan_yearly'),
                          title: 'Yearly plan',
                          // The billed amount is the largest line (App
                          // Review 3.1.2); the trial is the smaller line
                          // under it.
                          headline: '${status.yearly!.displayPrice} per '
                              '${status.yearly!.periodLabel}',
                          trial: status.yearly!.trialLabel != null
                              ? 'First ${status.yearly!.trialLabel}'
                              : status.yearly!.introPriceLabel,
                          caption: 'Auto-renews every year. Cancel anytime.',
                          action: status.yearly!.trialLabel != null
                              ? 'Try free for ${_trialLength(status.yearly!.trialLabel!)}'
                              : 'Subscribe',
                          afterAction: status.yearly!.trialLabel != null ||
                                  status.yearly!.introPriceLabel != null
                              ? 'then ${status.yearly!.displayPrice}/'
                                  '${status.yearly!.periodLabel}'
                              : null,
                          busy: status.busy,
                          onTap: service.buyYearly,
                        )
                      else
                        // No plan came back (store unreachable, products
                        // not live yet): offer another try instead of a
                        // dead end.
                        PanelTextKey(
                          key: const ValueKey('paywall-retry'),
                          label: 'Try again',
                          primary: false,
                          onPressed: status.busy ? null : service.loadProducts,
                        ),
                      Center(
                        child: TextButton(
                          style: linkStyle,
                          onPressed: status.busy ? null : service.restore,
                          child: const Text('Restore Purchases'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      const _FeatureList(),
                      const SizedBox(height: 16),
                      // No plan from the store, no price to state (a fixed
                      // one would be wrong outside the US); nothing can be
                      // bought then.
                      if (status.yearly != null)
                        _Disclosure(
                            yearly: status.yearly!, play: _onPlay(status)),
                    ],
                    const SizedBox(height: 4),
                    Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        TextButton(
                          style: linkStyle,
                          onPressed: () => _open(privacyPolicyUrl),
                          child: const Text('Privacy Policy'),
                        ),
                        TextButton(
                          style: linkStyle,
                          onPressed: () => _open(
                              _onPlay(status) ? playTermsUrl : termsOfUseUrl),
                          child: const Text('Terms of Use'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// "1 month free" → "1 month".
  String _trialLength(String trialLabel) =>
      trialLabel.replaceFirst(RegExp(r'\s+free$'), '');
}

/// What Pro includes today, in display order. Only features that work in
/// this build are listed: the paywall describes what the price buys now,
/// never planned work (App Review 3.1.2). The other [ProFeature] values
/// (placement advisor, PDF report, offline maps, iCloud) stay off it until
/// they ship.
List<ProFeature> get proIncludedFeatures => [
      ProFeature.guidedTests,
      ProFeature.rigProfiles,
      ProFeature.rigComparison,
      // iPhone only (no Live Activity on iPad or Android).
      if (LiveActivityService.deviceSupported) ProFeature.liveActivity,
      ProFeature.remoteBaseChange,
      ProFeature.reportStyles,
      ProFeature.multipleRelays,
      ProFeature.baseLogImport,
      ProFeature.networkDensity,
      // Only once the backend URL is configured.
      if (AppConstants.aiAnalysisUrl != null) ProFeature.aiAnalysis,
    ];

class _FeatureList extends StatelessWidget {
  const _FeatureList();

  static const _blurbs = {
    ProFeature.guidedTests: 'Say what to compare (antennas, nodes, range '
        'settings, TX power, reach) and the app plans the walk or drive, '
        'runs each setup and gives the verdict.',
    ProFeature.rigProfiles: 'More than $freeHardwareProfiles hardware '
        'profiles (your nodes, antennas and cables; $freeHardwareProfiles '
        'are free).',
    ProFeature.rigComparison: 'Compare nodes and antennas side by side.',
    ProFeature.liveActivity: 'Follow a recording on the lock screen and '
        'Dynamic Island: signal, link and range at a glance.',
    ProFeature.remoteBaseChange: 'Change the base\'s range setting or TX '
        'power from where you stand, with an automatic roll back if it goes '
        'quiet (Meshtastic).',
    ProFeature.reportStyles: 'Share Field Reports in the Pop, Bridge and '
        'Mission styles (Night and Basic are free).',
    ProFeature.baseLogImport: 'Bring the base logger\'s log into your '
        'sessions: for every lost ping, whether the base heard it, plus how '
        'busy the frequency was at the base.',
    ProFeature.networkDensity: 'See how many nodes you heard around each '
        'stretch of a network drive, on the map.',
    ProFeature.networkFilter: 'Tap a node to see only where you heard it '
        'on a network map.',
    ProFeature.multipleRelays: 'Test a mesh with two to six relay nodes '
        'between you and the base (one relay is free; Meshtastic).',
    ProFeature.aiAnalysis:
        'Plain-English read of a comparison or a Survey: what held up, '
            'what didn\'t, what to try next.',
  };

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    Widget row(Object mark, String title, String blurb, {Key? key}) =>
        MergeSemantics(
          key: key,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 24,
                  child: ExcludeSemantics(
                    child: mark is IconData
                        ? Icon(mark, size: 16, color: c.accentInk)
                        : Text('$mark',
                            style: PanelText.legend(context,
                                size: 15, color: c.accentInk)),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: PanelText.body(context, color: c.legend)
                              .copyWith(
                                  fontSize: 14.5, fontWeight: FontWeight.w700)),
                      Text(blurb, style: PanelText.body(context)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('Included with Pro',
                style: PanelText.legend(context, size: 12, color: c.silkscreen)
                    .copyWith(letterSpacing: 1.6)),
            const SizedBox(width: 10),
            Expanded(child: Container(height: 1, color: c.hairline)),
          ],
        ),
        const SizedBox(height: 12),
        for (final f in proIncludedFeatures) row('+', f.title, _blurbs[f]!),
        row(
          Icons.favorite_border,
          'Support an independent developer',
          '${AppInfo.displayName} is made by one person, with no ads and no '
              'tracking. Pro is what keeps it going.',
          key: const ValueKey('pro-support-indie'),
        ),
        const PanelNote(
          text: 'If Pro lapses, everything you made stays on your device and '
              'stays viewable and exportable. Only creating new Pro items '
              'needs Pro.',
        ),
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    super.key,
    required this.title,
    required this.headline,
    this.trial,
    required this.caption,
    required this.action,
    this.afterAction,
    required this.busy,
    required this.onTap,
  });

  final String title;

  /// The price, the largest line: "\$6.99 per year".
  final String headline;

  /// "First 1 month free", smaller than the price; null without a trial.
  final String? trial;
  final String caption;

  /// The button: "Try free for 1 month" or "Subscribe".
  final String action;

  /// Under the button with a trial: "then \$6.99/year".
  final String? afterAction;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: c.keyFace,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: c.keyEdge, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title.toUpperCase(),
              style: PanelText.silkscreen(context).copyWith(fontSize: 11)),
          const SizedBox(height: 6),
          Text(headline,
              key: const ValueKey('plan_yearly_price'),
              style: PanelText.forNumber(
                  PanelText.value(context, size: 26), headline)),
          if (trial != null)
            Text(trial!,
                key: const ValueKey('plan_yearly_trial'),
                style: PanelText.body(context, color: c.legend)
                    .copyWith(fontSize: 15)),
          Text(caption, style: PanelText.body(context, color: c.muted)),
          const SizedBox(height: 12),
          PanelTextKey(
            key: const ValueKey('plan_yearly_buy'),
            label: action,
            onPressed: busy ? null : onTap,
            child: busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : null,
          ),
          if (afterAction != null) ...[
            const SizedBox(height: 4),
            Text(afterAction!,
                key: const ValueKey('plan_yearly_then'),
                textAlign: TextAlign.center,
                style: PanelText.body(context).copyWith(fontSize: 14)),
          ],
        ],
      ),
    );
  }
}

/// Auto-renewable subscription disclosure (Apple-required; the Google Play
/// version names the Play Store instead of the Apple ID).
class _Disclosure extends StatelessWidget {
  const _Disclosure({required this.yearly, this.play = false});
  final ProOffer yearly;
  final bool play;

  @override
  Widget build(BuildContext context) {
    final price = yearly.displayPrice;
    if (play) {
      final intro = yearly.introPriceLabel;
      return Text(
        '${AppInfo.proName} (yearly): 1 year subscription, $price per year'
        '${intro == null ? '' : ' after an introductory price of $intro'}. '
        'Payment is charged to your Google Play account when you confirm '
        'the purchase or, with a free trial, when the trial ends unless you '
        'cancel before then. The subscription renews automatically every '
        'year until you cancel it. Manage or cancel in the Google Play Store '
        'app under Payments & subscriptions > Subscriptions.',
        style: PanelText.body(context, color: PanelColors.of(context).muted)
            .copyWith(fontSize: 12),
      );
    }
    final trial = yearly.trialLabel;
    final intro = yearly.introPriceLabel;
    return Text(
      '${AppInfo.proName} (yearly): 1 year subscription, $price per year'
      '${intro == null ? '' : ' after an introductory price of $intro'}. '
      '${trial == null ? 'Payment is charged to your Apple Account at '
          'confirmation of purchase.' : 'Starts with a free trial ($trial); '
          'payment is charged to your Apple Account when the trial ends '
          'unless you cancel at least 24 hours before it does.'} '
      'The subscription renews automatically unless it is cancelled at '
      'least 24 hours before the end of the current period. Your account is '
      'charged for renewal within 24 hours before the end of the period. '
      'Manage or cancel in Settings > your name > Subscriptions, or in the '
      'App Store under your account. Any unused part of a free trial is '
      'forfeited when you purchase a subscription.',
      style: PanelText.body(context, color: PanelColors.of(context).muted)
          .copyWith(fontSize: 12),
    );
  }
}

class _ActiveCard extends StatelessWidget {
  const _ActiveCard(
      {required this.status, required this.onManage, this.onContinue});
  final ProStatus status;
  final VoidCallback onManage;
  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) {
    final e = status.entitlement;
    final detail = switch (e.plan) {
      ProPlan.lifetime =>
        'Lifetime plan. Thank you for supporting ${AppInfo.displayName}!',
      // "Active until", not "renews": the store plugin gives us the expiry
      // but not whether auto-renew is still on, so "renews" would be wrong
      // after a cancel.
      // Google Play doesn't give the app an expiry date.
      ProPlan.yearly => e.untilLabel == null
          ? 'Yearly plan, active. '
              'Thank you for supporting ${AppInfo.displayName}!'
          : 'Yearly plan, active until ${e.untilLabel}. '
              'Thank you for supporting ${AppInfo.displayName}!',
      ProPlan.none => DemoMode.enabled
          ? 'Sample data demo: Pro features are on. Leave the demo to see '
              'the subscription.'
          : 'Pro is enabled for this build.',
    };
    final c = PanelColors.of(context);
    // Buttons sit under the display, not in it: the display is one
    // VoiceOver element and would hide them.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LcdReadout(
          key: const ValueKey('paywall-active'),
          semanticLabel: 'You have Pro. $detail',
          lamps: const [Lamp(label: 'Pro', on: true, semanticValue: 'active')],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('You have Pro',
                  style: PanelText.value(context, size: 22, color: c.lcdText)),
              const SizedBox(height: 6),
              Text(detail,
                  style: PanelText.body(context, color: c.lcdText)
                      .copyWith(fontSize: 14)),
            ],
          ),
        ),
        if (e.plan == ProPlan.yearly)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              style: TextButton.styleFrom(
                  foregroundColor: c.display, minimumSize: const Size(48, 48)),
              onPressed: onManage,
              child: const Text('Manage subscription'),
            ),
          ),
        if (onContinue != null) ...[
          const SizedBox(height: 10),
          PanelTextKey(
            key: const ValueKey('paywall-continue'),
            label: 'Continue',
            onPressed: onContinue,
          ),
        ],
      ],
    );
  }
}

/// One-time reminder about three weeks into a free trial (Andy
/// 2026-11-19): when it ends, what it then costs, and how to cancel.
/// Plain information, no urgency; keeping Pro needs nothing.
Future<void> showTrialReminder(
    BuildContext context, ProTrial trial, ProStoreKind store) {
  final onPlay = store == ProStoreKind.googlePlay;
  final date = DateFormat.yMMMd().format(trial.end);
  final price = trial.price == null ? '' : ' at ${trial.price} a year';
  final where = onPlay
      ? 'the Google Play app under Payments & subscriptions > Subscriptions'
      : 'Settings > your name > Subscriptions';
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      key: const ValueKey('trial-reminder'),
      title: const Text('Your free trial ends soon'),
      content: Text(
        'Your ${AppInfo.proName} free trial ends on $date. After that it '
        'renews$price unless you cancel '
        '${onPlay ? 'before then' : 'at least 24 hours before then'}. '
        'To keep Pro you '
        "don't need to do anything.\n\n"
        'To cancel, go to $where. Your maps, sessions and reports stay '
        'either way.',
      ),
      actions: [
        TextButton(
          key: const ValueKey('trial-reminder-manage'),
          onPressed: () {
            Navigator.of(context).pop();
            launchUrl(
                Uri.parse(onPlay
                    ? playManageSubscriptionsUrl
                    : manageSubscriptionsUrl),
                mode: LaunchMode.externalApplication);
          },
          child: const Text('Manage subscription'),
        ),
        FilledButton(
          key: const ValueKey('trial-reminder-ok'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

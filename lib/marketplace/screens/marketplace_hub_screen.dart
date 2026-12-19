import 'package:cargo_setu/services/location_service.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../controllers/marketplace_hub_controller.dart';
import '../models/marketplace_booking_model.dart';
import '../models/marketplace_enums.dart';
import '../models/marketplace_offer_model.dart';
import '../widgets/load_card_widget.dart';
import '../widgets/vehicle_filter_bar.dart';
import '../tracking/trip_step_widgets.dart';
import '../tracking/trip_tracking_screen.dart';
import '../widgets/truck_card_widget.dart';
import '../widgets/marketplace_filter_sheet.dart';
import '../widgets/offer_bottom_sheet.dart';
import '../widgets/collapsible_post_button.dart';
import 'booking_detail_screen.dart';
import 'create_load_post_screen.dart';
import 'create_truck_post_screen.dart';
import 'load_detail_screen.dart';
import 'truck_detail_screen.dart';
import 'my_bookings_screen.dart';
import 'marketplace_wallet_screen.dart';
import 'marketplace_chat_screen.dart';

/// Central discovery and transaction hub for the CargoSetu Two-Sided Marketplace.
/// Enables shippers to discover available truck capacity, truckers to find freight loads,
/// and both parties to manage My Bids, My Booking Requests, Incoming Requests, and My Listings.
class MarketplaceHubScreen extends StatefulWidget {
  final MarketplaceHubController? hubController;

  const MarketplaceHubScreen({super.key, this.hubController});

  @override
  State<MarketplaceHubScreen> createState() => _MarketplaceHubScreenState();
}

/// Owns the controller's lifetime: it is created with the screen and deleted with it, so a
/// different user logging in on the same device never sees the previous user's marketplace data.
class _MarketplaceHubScreenState extends State<MarketplaceHubScreen> {
  late final MarketplaceHubController _controller;
  bool _ownsController = false;

  @override
  void initState() {
    super.initState();
    if (widget.hubController != null) {
      _controller = widget.hubController!;
    } else if (Get.isRegistered<MarketplaceHubController>()) {
      _controller = Get.find<MarketplaceHubController>();
      // initState runs while the route is being built. Refreshing changes Rx values that
      // other Obx widgets (e.g. the dashboard's Marketplace tab) listen to, which Flutter
      // rejects during a build, so refresh after this frame instead.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controller.refreshIfStale();
      });
    } else {
      _controller = Get.put<MarketplaceHubController>(MarketplaceHubController());
      _ownsController = true;
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      Get.delete<MarketplaceHubController>();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _MarketplaceHubView(controller: _controller);
}

class _MarketplaceHubView extends StatelessWidget {
  final MarketplaceHubController controller;

  const _MarketplaceHubView({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: _buildAppBar(context, controller),
      body: Column(
        children: [
          // ─── Segmented Tab Switcher ───
          _buildSegmentedTabs(controller),

          // ─── Active Filter & Route Corridor Indicator Banner ───
          Obx(() {
            final hasFilters =
                controller.filterOrigin.value != null ||
                controller.filterDestination.value != null ||
                controller.filterCargoType.value != null;

            if (!hasFilters) return const SizedBox.shrink();

            final distKm = controller.filterRouteDistanceKm;
            final isTruckTab = controller.currentTabIndex.value == 1;

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.filter_list,
                        size: 14,
                        color: AppColors.primaryBlue,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Filtered by: @filterDescription'.trParams({'filterDescription': '${_filterDescription(controller)}'}),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF334155),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (distKm != null && distKm > 0) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          margin: const EdgeInsets.only(right: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            LocationService.formatDistanceKm(distKm),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primaryBlue,
                            ),
                          ),
                        ),
                      ],
                      InkWell(
                        onTap: () async {
                          final ok = await controller.saveCurrentFiltersAsAlert();
                          Get.snackbar(
                            ok ? 'Alert Saved'.tr : 'Could Not Save Alert'.tr,
                            ok
                                ? "We'll notify you when a matching @load is posted.".trParams({'load': "${controller.currentTabIndex.value == 1 ? 'truck' : 'load'}"})
                                : controller.lastActionError,
                            snackPosition: SnackPosition.TOP,
                          );
                        },
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          child: Icon(
                            Icons.notifications_active_outlined,
                            size: 18,
                            color: AppColors.primaryBlue,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: controller.clearFilters,
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          child: Text(
                            'Clear'.tr,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFEF4444),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (isTruckTab &&
                      (controller.filterOrigin.value != null ||
                          controller.filterDestination.value != null)) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.radar,
                          size: 13,
                          color: Color(0xFF059669),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            'Showing trucks within ${controller.filterRadiusKm.value.round()} km of '
                            '${controller.filterOrigin.value ?? "Any"} → ${controller.filterDestination.value ?? "Any"}'
                            '${distKm != null && distKm > 0 ? " (${LocationService.formatDistanceKm(distKm)})" : ""}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF065F46),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            );
          }),

          // ─── Feed / Activity Content ───
          // Scrolling down tucks the Post button into the right edge so it never covers
          // a card's Bid / Request button; scrolling back up brings it out again.
          Expanded(
            child: NotificationListener<UserScrollNotification>(
              onNotification: (n) {
                if (n.metrics.axis != Axis.vertical) return false;
                if (n.direction == ScrollDirection.reverse) {
                  controller.postButtonCollapsed.value = true;
                } else if (n.direction == ScrollDirection.forward &&
                    n.metrics.pixels <= n.metrics.minScrollExtent + 8) {
                  controller.postButtonCollapsed.value = false;
                }
                return false;
              },
              child: Obx(() {
              if (controller.isLoading.value &&
                  controller.currentTabIndex.value != 2) {
                return const Center(child: CircularProgressIndicator());
              }

              if (controller.errorMessage.value.isNotEmpty &&
                  controller.currentTabIndex.value != 2) {
                return _buildErrorState(controller);
              }

              final tab = controller.currentTabIndex.value;
              if (tab == 0) {
                return _buildLoadsList(controller);
              } else if (tab == 1) {
                return _buildTrucksList(controller);
              } else {
                return _buildMyActivitySection(context, controller);
              }
            }),
            ),
          ),
        ],
      ),
      floatingActionButton: _buildPostFloatingButton(context, controller),
    );
  }

  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    MarketplaceHubController controller,
  ) {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      titleSpacing: 0,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.hub_outlined, color: AppColors.primaryBlue, size: 22),
          SizedBox(width: 8),
          Text(
            'Marketplace'.tr,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
        ],
      ),
      actions: [
        Obx(() {
          final hasFilters =
              controller.filterOrigin.value != null ||
              controller.filterDestination.value != null ||
              controller.filterCargoType.value != null;
          return IconButton(
            icon: Badge(
              isLabelVisible: hasFilters,
              smallSize: 8,
              backgroundColor: AppColors.primaryBlue,
              child: const Icon(Icons.tune, color: Color(0xFF334155)),
            ),
            tooltip: 'Filter Listings'.tr,
            onPressed: () {
              MarketplaceFilterSheet.show(
                context: context,
                origin: controller.filterOrigin.value,
                destination: controller.filterDestination.value,
                originLat: controller.filterOriginLat.value,
                originLng: controller.filterOriginLng.value,
                destLat: controller.filterDestLat.value,
                destLng: controller.filterDestLng.value,
                cargoType: controller.filterCargoType.value,
                isTruckSearch: controller.currentTabIndex.value == 1,
                onApply: controller.applyFilters,
              );
            },
          );
        }),
        IconButton(
          icon: const Icon(Icons.chat_bubble_outline, color: Color(0xFF334155)),
          tooltip: 'Marketplace Chat'.tr,
          onPressed: () => Get.to(() => const MarketplaceChatScreen()),
        ),
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert, color: Color(0xFF334155)),
          tooltip: 'Marketplace Options'.tr,
          onSelected: (val) {
            if (val == 'bookings') {
              Get.to(() => const MyBookingsScreen(initialTab: 0));
            } else if (val == 'incoming') {
              Get.to(() => const MyBookingsScreen(initialTab: 1));
            } else if (val == 'activity') {
              controller.setTab(2);
            } else if (val == 'wallet') {
              Get.to(() => const MarketplaceWalletScreen());
            } else if (val == 'alerts') {
              _showSavedSearchesSheet(context, controller);
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'activity',
              child: Row(
                children: [
                  Icon(
                    Icons.assignment_ind_outlined,
                    size: 18,
                    color: Color(0xFF334155),
                  ),
                  SizedBox(width: 10),
                  Text('My Activity & Bids'.tr, style: TextStyle(fontSize: 14)),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'bookings',
              child: Row(
                children: [
                  Icon(
                    Icons.receipt_long_outlined,
                    size: 18,
                    color: Color(0xFF334155),
                  ),
                  SizedBox(width: 10),
                  Text('My Booking Requests'.tr, style: TextStyle(fontSize: 14)),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'incoming',
              child: Row(
                children: [
                  Icon(
                    Icons.move_to_inbox_outlined,
                    size: 18,
                    color: Color(0xFF334155),
                  ),
                  SizedBox(width: 10),
                  Text('Incoming Requests'.tr, style: TextStyle(fontSize: 14)),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'alerts',
              child: Row(
                children: [
                  Icon(
                    Icons.notifications_active_outlined,
                    size: 18,
                    color: Color(0xFF334155),
                  ),
                  SizedBox(width: 10),
                  Text('Saved Searches & Alerts'.tr, style: TextStyle(fontSize: 14)),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'wallet',
              child: Row(
                children: [
                  Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 18,
                    color: Color(0xFF334155),
                  ),
                  SizedBox(width: 10),
                  Text('Escrow Wallet'.tr, style: TextStyle(fontSize: 14)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(width: 4),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(color: const Color(0xFFE2E8F0), height: 1),
      ),
    );
  }

  Widget _buildSegmentedTabs(MarketplaceHubController controller) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Obx(() {
        final activeTab = controller.currentTabIndex.value;
        final badgeCount = controller.pendingIncomingCount;
        return Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              _tabButton(
                title: 'Find Loads'.tr,
                icon: Icons.inventory_2_outlined,
                isSelected: activeTab == 0,
                onTap: () => controller.setTab(0),
              ),
              _tabButton(
                title: 'Find Trucks'.tr,
                icon: Icons.local_shipping_outlined,
                isSelected: activeTab == 1,
                onTap: () => controller.setTab(1),
              ),
              _tabButton(
                title: 'My Activity'.tr,
                icon: Icons.assignment_outlined,
                isSelected: activeTab == 2,
                badgeCount: badgeCount,
                onTap: () => controller.setTab(2),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _tabButton({
    required String title,
    required IconData icon,
    required bool isSelected,
    int badgeCount = 0,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(
              color: isSelected ? Colors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: isSelected
                      ? AppColors.primaryBlue
                      : const Color(0xFF64748B),
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w600,
                      color: isSelected
                          ? const Color(0xFF0F172A)
                          : const Color(0xFF64748B),
                    ),
                  ),
                ),
                if (badgeCount > 0) ...[
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$badgeCount',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoadsList(MarketplaceHubController controller) {
    final listView = controller.loads.isEmpty
        ? _scrollableEmpty(
            _buildEmptyState(
              title: 'No Loads Found'.tr,
              subtitle: controller.hasActiveFilters
                  ? 'No active loads match your filters. Try a wider radius, or save this search to get an alert.'.tr
                  : 'There are no active freight load postings right now.'.tr,
              buttonLabel: 'Post a Load'.tr,
              onButtonTap: () async {
                final created = await Get.to(() => const CreateLoadPostScreen());
                if (created == true) controller.fetchLoads();
              },
            ),
          )
        : NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n.metrics.pixels >= n.metrics.maxScrollExtent - 300) {
                controller.loadMoreLoads();
              }
              return false;
            },
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: controller.loads.length + 1,
              itemBuilder: (context, index) {
                if (index == controller.loads.length) {
                  return _listFooter(controller, controller.loadsHasMore.value);
                }
                final load = controller.loads[index];
                Future<void> open() async {
                  final changed = await Get.to(
                    () => LoadDetailScreen(load: load, service: controller.service),
                  );
                  if (changed == true) controller.fetchLoads();
                }
                // Bidding and instant booking happen on the detail screen's bid bar.
                return LoadCardWidget(load: load, onTap: open, onBidTap: open);
              },
            ),
          );

    return Column(
      children: [
        Obx(() => VehicleFilterBar(
              filter: controller.vehicleFilter.value,
              onChanged: controller.setVehicleFilter,
            )),
        _sortBar<LoadSort>(
          values: LoadSort.values,
          selected: controller.loadSort.value,
          labelOf: (s) => s.label,
          onSelected: controller.setLoadSort,
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: controller.fetchLoads,
            color: AppColors.primaryBlue,
            child: listView,
          ),
        ),
      ],
    );
  }

  Widget _buildTrucksList(MarketplaceHubController controller) {
    final listView = controller.trucks.isEmpty
        ? _scrollableEmpty(
            _buildEmptyState(
              title: 'No Available Trucks'.tr,
              subtitle:
                  controller.filterOrigin.value != null ||
                      controller.filterDestination.value != null
                  ? 'No trucks found within @round km of the selected route corridor.'.trParams({'round': '${controller.filterRadiusKm.value.round()}'})
                  : 'There are no active truck capacity postings right now.'.tr,
              buttonLabel: 'Post Available Truck'.tr,
              onButtonTap: () async {
                final created = await Get.to(() => const CreateTruckPostScreen());
                if (created == true) controller.fetchTrucks();
              },
            ),
          )
        : NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n.metrics.pixels >= n.metrics.maxScrollExtent - 300) {
                controller.loadMoreTrucks();
              }
              return false;
            },
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: controller.trucks.length + 1,
              itemBuilder: (context, index) {
                if (index == controller.trucks.length) {
                  return _listFooter(controller, controller.trucksHasMore.value);
                }
                final truck = controller.trucks[index];
                return TruckCardWidget(
                  truck: truck,
                  onTap: () async {
                    final changed = await Get.to(
                      () => TruckDetailScreen(truck: truck, service: controller.service),
                    );
                    if (changed == true) controller.fetchTrucks();
                  },
                  onBookTap: () => Get.to(
                    () => TruckDetailScreen(truck: truck, service: controller.service),
                  ),
                );
              },
            ),
          );

    return Column(
      children: [
        _sortBar<TruckSort>(
          values: TruckSort.values,
          selected: controller.truckSort.value,
          labelOf: (s) => s.label,
          onSelected: controller.setTruckSort,
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: controller.fetchTrucks,
            color: AppColors.primaryBlue,
            child: listView,
          ),
        ),
      ],
    );
  }

  /// Makes an empty state pull-to-refreshable (RefreshIndicator needs a scrollable child).
  Widget _scrollableEmpty(Widget child) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: child,
        ),
      ),
    );
  }

  Widget _listFooter(MarketplaceHubController controller, bool hasMore) {
    if (hasMore || controller.isLoadingMore.value) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      );
    }
    return const SizedBox(height: 72); // room above the FAB
  }

  Widget _sortBar<T>({
    required List<T> values,
    required T selected,
    required String Function(T) labelOf,
    required void Function(T) onSelected,
  }) {
    return Container(
      color: Colors.white,
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        itemCount: values.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final value = values[i];
          return ChoiceChip(
            label: Text(labelOf(value), style: const TextStyle(fontSize: 12)),
            selected: value == selected,
            onSelected: (_) => onSelected(value),
            selectedColor: AppColors.primaryBlueLight,
            visualDensity: VisualDensity.compact,
          );
        },
      ),
    );
  }

  // ─── MY ACTIVITY SECTION (Sub-tabs: My Bids | My Requests | Incoming | My Listings) ───
  Widget _buildMyActivitySection(
    BuildContext context,
    MarketplaceHubController controller,
  ) {
    return _MyActivityTabs(
      controller: controller,
      pageBuilder: (ctx, index) => _activityPage(ctx, controller, index),
    );
  }

  /// One page of My Activity. Pages: 0 Ongoing, 1 Received, 2 Bids sent, 3 Requests sent, 4 My posts.
  Widget _activityPage(BuildContext context, MarketplaceHubController controller, int index) {
    return Obx(() {
      final nothingLoaded = controller.myBids.isEmpty &&
          controller.myOutgoingBookings.isEmpty &&
          controller.incomingBookings.isEmpty &&
          controller.incomingOffers.isEmpty &&
          controller.myLoads.isEmpty &&
          controller.myTrucks.isEmpty;
      // Only block the screen on the first load; later refreshes keep the lists visible.
      if (controller.isActivityLoading.value && nothingLoaded) {
        return const Center(child: CircularProgressIndicator());
      }
      if (controller.activityError.value.isNotEmpty && nothingLoaded) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off, size: 44, color: Color(0xFFEF4444)),
                const SizedBox(height: 10),
                Text(controller.activityError.value, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: controller.fetchMyActivity,
                  child: Text('Try Again'.tr),
                ),
              ],
            ),
          ),
        );
      }
      switch (index) {
        case 0:
          return _buildOngoingTab(context, controller);
        case 1:
          return _buildIncomingRequestsTab(context, controller);
        case 2:
          return _buildMyBidsTab(context, controller);
        case 3:
          return _buildMyOutgoingBookingsTab(context, controller);
        default:
          return _buildMyListingsTab(context, controller);
      }
    });
  }

  // ─── 0. ONGOING ORDERS (confirmed / in transit, both sides) ───
  Widget _buildOngoingTab(BuildContext context, MarketplaceHubController controller) {
    final orders = controller.ongoingBookings;
    if (orders.isEmpty) {
      return RefreshIndicator(
        onRefresh: controller.fetchMyActivity,
        child: _scrollableEmpty(
          _buildEmptyState(
            title: 'No ongoing orders'.tr,
            subtitle: 'Confirmed bookings and trips on the road show here until they are delivered.'.tr,
            buttonLabel: 'Find Loads'.tr,
            onButtonTap: () => controller.setTab(0),
          ),
        ),
      );
    }
    final currencyFormatter = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
    return RefreshIndicator(
      onRefresh: controller.fetchMyActivity,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: orders.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final booking = orders[index];
          return _buildBookingActivityCard(
            context: context,
            controller: controller,
            booking: booking,
            isIncoming: controller.isIncomingBooking(booking),
            currencyFormatter: currencyFormatter,
          );
        },
      ),
    );
  }

  // ─── 1. MY BIDS TAB ───
  Widget _buildMyBidsTab(
    BuildContext context,
    MarketplaceHubController controller,
  ) {
    final bids = controller.myBids
        .where((o) => o.status != OfferStatus.COUNTERED)
        .toList();
    if (bids.isEmpty) {
      return RefreshIndicator(
        onRefresh: controller.fetchMyActivity,
        child: _scrollableEmpty(
          _buildEmptyState(
        title: 'No Bids Submitted Yet'.tr,
        subtitle:
            'Bids and price offers you place on freight loads or trucks will appear here.'.tr,
        buttonLabel: 'Browse Loads'.tr,
        onButtonTap: () => controller.setTab(0),
          ),
        ),
      );
    }

    final currencyFormatter = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 0,
    );

    return RefreshIndicator(
      onRefresh: controller.fetchMyActivity,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: bids.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final offer = bids[index];
          return _buildOfferActivityCard(
            context: context,
            controller: controller,
            offer: offer,
            isIncoming: false,
            currencyFormatter: currencyFormatter,
          );
        },
      ),
    );
  }

  // ─── 2. MY BOOKING REQUESTS TAB (OUTGOING) ───
  Widget _buildMyOutgoingBookingsTab(
    BuildContext context,
    MarketplaceHubController controller,
  ) {
    final requests = controller.myOutgoingBookings.where((b) => !controller.isOngoing(b)).toList();
    if (requests.isEmpty) {
      return RefreshIndicator(
        onRefresh: controller.fetchMyActivity,
        child: _scrollableEmpty(
          _buildEmptyState(
        title: 'No Outgoing Booking Requests'.tr,
        subtitle:
            'Truck capacity requests you send to transporters will appear here with live approval status.'.tr,
        buttonLabel: 'Find Trucks'.tr,
        onButtonTap: () => controller.setTab(1),
          ),
        ),
      );
    }

    final currencyFormatter = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 0,
    );

    return RefreshIndicator(
      onRefresh: controller.fetchMyActivity,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: requests.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final booking = requests[index];
          return _buildBookingActivityCard(
            context: context,
            controller: controller,
            booking: booking,
            isIncoming: false,
            currencyFormatter: currencyFormatter,
          );
        },
      ),
    );
  }

  // ─── 3. INCOMING REQUESTS TAB (RECEIVED ON OWNED LISTINGS) ───
  Widget _buildIncomingRequestsTab(
    BuildContext context,
    MarketplaceHubController controller,
  ) {
    final offers = controller.incomingOffers
        .where((o) => o.status != OfferStatus.COUNTERED)
        .toList();
    final incoming = controller.incomingBookings.where((b) => !controller.isOngoing(b)).toList();
    if (incoming.isEmpty && offers.isEmpty) {
      return RefreshIndicator(
        onRefresh: controller.fetchMyActivity,
        child: _scrollableEmpty(
          _buildEmptyState(
        title: 'No Incoming Requests Yet'.tr,
        subtitle:
            'Booking requests and bids received on your load or truck listings will appear here for approval.'.tr,
        buttonLabel: 'Create Listing'.tr,
        onButtonTap: () => _showPostChoiceSheet(context, controller),
          ),
        ),
      );
    }

    final currencyFormatter = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 0,
    );

    return RefreshIndicator(
      onRefresh: controller.fetchMyActivity,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (incoming.isNotEmpty) ...[
            Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Text(
                'Incoming Booking Requests'.tr,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
            ...incoming.map(
              (b) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _buildBookingActivityCard(
                  context: context,
                  controller: controller,
                  booking: b,
                  isIncoming: true,
                  currencyFormatter: currencyFormatter,
                ),
              ),
            ),
          ],
          if (offers.isNotEmpty) ...[
            Padding(
              padding: EdgeInsets.only(top: 6, bottom: 10),
              child: Text(
                'Incoming Bids & Price Offers'.tr,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
            ...offers.map(
              (o) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _buildOfferActivityCard(
                  context: context,
                  controller: controller,
                  offer: o,
                  isIncoming: true,
                  currencyFormatter: currencyFormatter,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ─── 4. MY LISTINGS TAB (OWNED LOADS + TRUCKS) ───
  Widget _buildMyListingsTab(
    BuildContext context,
    MarketplaceHubController controller,
  ) {
    if (controller.myLoads.isEmpty && controller.myTrucks.isEmpty) {
      return RefreshIndicator(
        onRefresh: controller.fetchMyActivity,
        child: _scrollableEmpty(
          _buildEmptyState(
        title: 'You Have No Active Posts'.tr,
        subtitle:
            'Post loads or truck availability to connect with freight partners across India.'.tr,
        buttonLabel: 'Create Post'.tr,
        onButtonTap: () => _showPostChoiceSheet(context, controller),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: controller.fetchMyActivity,
      color: AppColors.primaryBlue,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (controller.myLoads.isNotEmpty) ...[
            Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Text(
                'My Load Postings'.tr,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
            ...controller.myLoads.map(
              (load) => Column(
                children: [
                  LoadCardWidget(
                    load: load,
                    onTap: () => Get.to(
                      () =>
                          LoadDetailScreen(load: load, service: controller.service),
                    ),
                    onBidTap: () => Get.to(
                      () =>
                          LoadDetailScreen(load: load, service: controller.service),
                    ),
                  ),
                  if (load.listingId != null &&
                      load.status != ListingStatus.BOOKED &&
                      load.status != ListingStatus.IN_PROGRESS &&
                      load.status != ListingStatus.COMPLETED &&
                      load.status != ListingStatus.CLOSED &&
                      load.status != ListingStatus.CANCELLED)
                    _editPostBar(() async {
                      final updated = await Get.to(() => CreateLoadPostScreen(existing: load));
                      if (updated == true) {
                        controller.fetchMyActivity();
                        controller.fetchLoads();
                      }
                    }),
                  if (load.status == ListingStatus.EXPIRED && load.listingId != null)
                    _renewBanner(controller, load.listingId!, isLoad: true),
                ],
              ),
            ),
          ],
          if (controller.myTrucks.isNotEmpty) ...[
            Padding(
              padding: EdgeInsets.only(top: 8, bottom: 10),
              child: Text(
                'My Truck Availability Postings'.tr,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
            ...controller.myTrucks.map(
              (truck) => Column(
                children: [
                  TruckCardWidget(
                    truck: truck,
                    onTap: () => Get.to(
                      () => TruckDetailScreen(
                        truck: truck,
                        service: controller.service,
                      ),
                    ),
                    onBookTap: () => Get.to(
                      () => TruckDetailScreen(
                        truck: truck,
                        service: controller.service,
                      ),
                    ),
                  ),
                  if (truck.listingId != null &&
                      truck.status != ListingStatus.BOOKED &&
                      truck.status != ListingStatus.IN_PROGRESS &&
                      truck.status != ListingStatus.COMPLETED &&
                      truck.status != ListingStatus.CLOSED &&
                      truck.status != ListingStatus.CANCELLED)
                    _editPostBar(() async {
                      final updated = await Get.to(() => CreateTruckPostScreen(existing: truck));
                      if (updated == true) {
                        controller.fetchMyActivity();
                        controller.fetchTrucks();
                      }
                    }),
                  if (truck.status == ListingStatus.EXPIRED && truck.listingId != null)
                    _renewBanner(controller, truck.listingId!, isLoad: false),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOfferActivityCard({
    required BuildContext context,
    required MarketplaceHubController controller,
    required MarketplaceOfferModel offer,
    required bool isIncoming,
    required NumberFormat currencyFormatter,
  }) {
    final routeText =
        (offer.originCity != null && offer.destinationCity != null)
        ? '${offer.originCity} → ${offer.destinationCity}'
        : (offer.listingNumber ?? 'Marketplace Listing'.tr);
    final counterpartName = isIncoming
        ? (offer.offeredByCompanyName ?? 'Bidder Company'.tr)
        : (offer.listingOwnerCompanyName ?? 'Listing Owner'.tr);
    // In "Incoming" I am the listing owner; in "My Bids" I am the bidder. Only the live PENDING
    // offer is actionable, and only by the party it is waiting on (never its author).
    final myCompanyId = isIncoming ? offer.listingOwnerCompanyId : offer.bidderCompanyId;
    final canAct = offer.isAwaiting(myCompanyId);
    final canWithdraw = offer.isMinePending(myCompanyId);
    final isCounterFromOtherSide = canAct && offer.parentOfferId != null;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primaryBlueLight,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          offer.listingNumber ?? (offer.listingType?.name ?? 'BID'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryBlue,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        counterpartName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF334155),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _buildOfferStatusBadge(offer.status),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      routeText,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    if (offer.listingAskingPrice != null &&
                        offer.listingAskingPrice! > 0)
                      Text(
                        'Asking Price: @format'.trParams({'format': '${currencyFormatter.format(offer.listingAskingPrice)}'}),
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    currencyFormatter.format(offer.offeredAmount),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryBlue,
                    ),
                  ),
                  Text(
                    offer.createdByCompanyId != null &&
                            offer.createdByCompanyId == offer.listingOwnerCompanyId
                        ? (isIncoming ? 'Your Counter'.tr : 'Owner Counter'.tr)
                        : (isIncoming ? 'Offered Rate'.tr : 'Your Bid'.tr),
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (offer.latestCounterAmount != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.swap_horiz,
                    size: 15,
                    color: Color(0xFF2563EB),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Latest Counter-Offer: ${currencyFormatter.format(offer.latestCounterAmount)}'
                      '${offer.latestCounterRemarks != null && offer.latestCounterRemarks!.isNotEmpty ? " · ${offer.latestCounterRemarks}" : ""}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1E40AF),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (offer.remarks != null && offer.remarks!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Note: @remarks'.trParams({'remarks': '${offer.remarks}'}),
              style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
            ),
          ],
          const SizedBox(height: 10),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (canAct && offer.id != null) ...[
                ElevatedButton.icon(
                  onPressed: () async {
                    final ok = await controller.acceptOffer(offer.id!);
                    Get.snackbar(
                      ok ? 'Offer Accepted'.tr : 'Could Not Accept Offer'.tr,
                      ok
                          ? (controller.lastActionMessage ??
                                'Booking confirmed. Find it under My Bookings.'.tr)
                          : controller.lastActionError,
                      backgroundColor: ok ? const Color(0xFF059669) : const Color(0xFF991B1B),
                      colorText: Colors.white,
                    );
                  },
                  icon: const Icon(Icons.check, size: 15),
                  label: Text(isCounterFromOtherSide ? 'Accept Counter'.tr : 'Accept'.tr),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF059669),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    OfferBottomSheet.show(
                      context: context,
                      title: 'Send Counter-Offer'.tr,
                      routeSubtitle: routeText,
                      targetPrice: offer.offeredAmount,
                      initialTerms: offer.paymentTerms,
                      initialAdvancePct: offer.advancePercentage,
                      onSubmit: (amount, advancePct, terms, remarks) async {
                        final ok = await controller.sendCounterOffer(
                          offerId: offer.id!,
                          amount: amount,
                          advancePct: advancePct,
                          paymentTerms: terms,
                          remarks: remarks,
                        );
                        Get.snackbar(
                          ok ? 'Counter-Offer Sent'.tr : 'Counter-Offer Failed'.tr,
                          ok
                              ? 'Proposed ₹@toStringAsFixed'.trParams({'toStringAsFixed': '${amount.toStringAsFixed(0)}'})
                              : controller.lastActionError,
                          backgroundColor: ok ? AppColors.primaryBlue : const Color(0xFF991B1B),
                          colorText: Colors.white,
                        );
                      },
                    );
                  },
                  icon: const Icon(Icons.swap_horiz, size: 15),
                  label: Text('Counter'.tr),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryBlue,
                    side: const BorderSide(color: AppColors.primaryBlue),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final ok = await controller.rejectOffer(offer.id!);
                    Get.snackbar(
                      ok ? 'Offer Rejected'.tr : 'Could Not Reject'.tr,
                      ok ? 'Offer has been declined.'.tr : controller.lastActionError,
                      backgroundColor: const Color(0xFF991B1B),
                      colorText: Colors.white,
                    );
                  },
                  icon: const Icon(Icons.close, size: 15),
                  label: Text('Reject'.tr),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFDC2626),
                    side: const BorderSide(color: Color(0xFFFECACA)),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
              if (canWithdraw && offer.id != null)
                OutlinedButton.icon(
                  onPressed: () async {
                    final ok = await controller.rejectOffer(offer.id!);
                    Get.snackbar(
                      ok ? 'Offer Withdrawn'.tr : 'Could Not Withdraw'.tr,
                      ok ? 'Your offer has been withdrawn.'.tr : controller.lastActionError,
                      snackPosition: SnackPosition.TOP,
                    );
                  },
                  icon: const Icon(Icons.undo, size: 15),
                  label: Text('Withdraw'.tr),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF475569),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              if (offer.id != null &&
                  (offer.parentOfferId != null || offer.status == OfferStatus.ACCEPTED))
                TextButton.icon(
                  onPressed: () => _showOfferThread(context, controller, offer.id!, currencyFormatter),
                  icon: const Icon(Icons.history, size: 15),
                  label: Text('History'.tr),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF475569),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              TextButton.icon(
                onPressed: () async {
                  final targetCompanyId = isIncoming
                      ? offer.offeredByCompanyId
                      : offer.listingOwnerCompanyId;
                  if (targetCompanyId != null) {
                    final convo = await controller.service.startConversation(
                      listingId: offer.listingId,
                      participantCompanyId: targetCompanyId,
                      initialMessage: 'Regarding offer on @routeText'.trParams({'routeText': '$routeText'}),
                    );
                    if (convo != null && convo.id != null) {
                      Get.to(
                        () => MarketplaceChatScreen(
                          conversationId: convo.id,
                          title: counterpartName,
                        ),
                      );
                      return;
                    }
                  }
                  Get.to(() => const MarketplaceChatScreen());
                },
                icon: const Icon(Icons.chat_bubble_outline, size: 15),
                label: Text('Chat'.tr),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF475569),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String? _tripException(String? state) =>
      const {'DELAYED', 'BREAKDOWN', 'ACCIDENT', 'DISPUTED', 'CANCELLED'}.contains(state) ? state : null;

  Widget _buildBookingActivityCard({
    required BuildContext context,
    required MarketplaceHubController controller,
    required MarketplaceBookingModel booking,
    required bool isIncoming,
    required NumberFormat currencyFormatter,
  }) {
    final routeText =
        (booking.originCity != null && booking.destinationCity != null)
        ? '${booking.originCity} → ${booking.destinationCity}'
        : (booking.bookingNumber ?? 'Booking Request'.tr);
    final counterpartName = isIncoming
        ? (booking.requestedByCompanyName ??
              booking.shipperCompanyName ??
              'Requester Company'.tr)
        : (booking.listingOwnerCompanyName ??
              booking.transporterCompanyName ??
              'Listing Owner'.tr);
    final canApprove =
        isIncoming &&
        (booking.status == BookingStatus.PENDING_APPROVAL ||
            booking.status == BookingStatus.REQUESTED);
    // A counter can only be answered by the side that did not send it.
    final canRespondCounter =
        booking.status == BookingStatus.COUNTERED &&
        (booking.lastActionByCompanyId == null ||
            booking.lastActionByCompanyId !=
                (isIncoming ? booking.listingOwnerCompanyId : booking.requestedByCompanyId));

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: InkWell(
        onTap: () async {
          final changed = await Get.to(
            () => BookingDetailScreen(
              booking: booking,
              isIncomingRequest: isIncoming,
              service: controller.service,
            ),
          );
          if (changed == true) controller.fetchMyActivity();
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          booking.bookingNumber ?? 'BOOKING REQ'.tr,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF334155),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          counterpartName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF334155),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _buildBookingStatusBadge(booking.status),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        routeText,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      if (booking.requestedCapacity != null &&
                          booking.requestedCapacity! > 0)
                        Text(
                          'Requested Capacity: @requestedCapacity @TONNE'.trParams({'requestedCapacity': '${booking.requestedCapacity}', 'TONNE': '${booking.capacityUnit ?? "TONNE"}'}),
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      currencyFormatter.format(
                        booking.proposedFreight ?? booking.agreedFreight,
                      ),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                    Text(
                      booking.status == BookingStatus.CONFIRMED
                          ? 'Confirmed'.tr
                          : 'Proposed'.tr,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if (booking.counterFreight != null &&
                booking.status == BookingStatus.COUNTERED) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: Text(
                  'Counter Freight: @format'.trParams({'format': '${currencyFormatter.format(booking.counterFreight)}'}),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E40AF),
                  ),
                ),
              ),
            ],
            if (booking.rejectionReason != null &&
                booking.rejectionReason!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Rejection Reason: @rejectionReason'.trParams({'rejectionReason': '${booking.rejectionReason}'}),
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF991B1B),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (controller.isOngoing(booking)) ...[
              const SizedBox(height: 12),
              TripProgressBar(step: booking.tripStep, exception: _tripException(booking.tripState)),
            ],
            const SizedBox(height: 10),
            const Divider(height: 1, color: Color(0xFFF1F5F9)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (controller.isOngoing(booking) && booking.id != null && booking.tripId != null)
                  FilledButton.icon(
                    key: ValueKey('track-${booking.id}'),
                    onPressed: () => Get.to(() => TripTrackingScreen(bookingId: booking.id!, service: controller.service)),
                    icon: const Icon(Icons.location_on_outlined, size: 16),
                    label: Text('Track'.tr),
                    style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                  ),
                if ((canApprove || canRespondCounter) &&
                    booking.id != null) ...[
                  ElevatedButton.icon(
                    onPressed: () async {
                      final ok = await controller.acceptBookingRequest(
                        booking.id!,
                      );
                      if (ok) {
                        Get.snackbar(
                          'Booking Confirmed'.tr,
                          'Booking request has been approved and confirmed.'.tr,
                          backgroundColor: const Color(0xFF059669),
                          colorText: Colors.white,
                        );
                      } else {
                        Get.snackbar('Action Failed'.tr, controller.lastActionError, snackPosition: SnackPosition.TOP);
                      }
                    },
                    icon: const Icon(Icons.check, size: 15),
                    label: Text(
                      canRespondCounter ? 'Accept Counter'.tr : 'Accept'.tr,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  if (canApprove)
                    OutlinedButton.icon(
                      onPressed: () =>
                          _promptBookingCounter(context, controller, booking),
                      icon: const Icon(Icons.swap_horiz, size: 15),
                      label: Text('Counter'.tr),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryBlue,
                        side: const BorderSide(color: AppColors.primaryBlue),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  OutlinedButton.icon(
                    onPressed: () =>
                        _promptBookingReject(context, controller, booking),
                    icon: const Icon(Icons.close, size: 15),
                    label: Text('Reject'.tr),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFDC2626),
                      side: const BorderSide(color: Color(0xFFFECACA)),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
                TextButton.icon(
                  onPressed: () => Get.to(
                    () => BookingDetailScreen(
                      booking: booking,
                      isIncomingRequest: isIncoming,
                      service: controller.service,
                    ),
                  ),
                  icon: const Icon(Icons.visibility_outlined, size: 15),
                  label: Text('Details'.tr),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primaryBlue,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final targetCompanyId = isIncoming
                        ? (booking.requestedByCompanyId ??
                              booking.shipperCompanyId)
                        : (booking.listingOwnerCompanyId ??
                              booking.transporterCompanyId);
                    if (targetCompanyId != null) {
                      final convo = await controller.service.startConversation(
                        bookingId: booking.id,
                        listingId: booking.listingId,
                        participantCompanyId: targetCompanyId,
                        initialMessage:
                            'Regarding booking @bookingNumber'.trParams({'bookingNumber': '${booking.bookingNumber ?? ""}'}),
                      );
                      if (convo != null && convo.id != null) {
                        Get.to(
                          () => MarketplaceChatScreen(
                            conversationId: convo.id,
                            title: counterpartName,
                          ),
                        );
                        return;
                      }
                    }
                    Get.to(() => const MarketplaceChatScreen());
                  },
                  icon: const Icon(Icons.chat_bubble_outline, size: 15),
                  label: Text('Chat'.tr),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF475569),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _promptBookingCounter(
    BuildContext context,
    MarketplaceHubController controller,
    MarketplaceBookingModel booking,
  ) {
    final freightCtrl = TextEditingController(
      text: (booking.proposedFreight ?? booking.agreedFreight).toStringAsFixed(
        0,
      ),
    );
    final remarksCtrl = TextEditingController();

    Get.defaultDialog(
      title: 'Propose Counter Freight'.tr,
      titleStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      contentPadding: const EdgeInsets.all(16),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: freightCtrl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Counter Freight Amount (₹)'.tr,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: remarksCtrl,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: 'Remarks (Optional)'.tr,
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      textConfirm: 'Send Counter'.tr,
      textCancel: 'Cancel'.tr,
      confirmTextColor: Colors.white,
      buttonColor: AppColors.primaryBlue,
      onConfirm: () async {
        final val = double.tryParse(freightCtrl.text.trim()) ?? 0;
        if (val <= 0 || booking.id == null) return;
        Get.back();
        final ok = await controller.counterBookingRequest(
          booking.id!,
          counterFreight: val,
          remarks: remarksCtrl.text.trim().isNotEmpty
              ? remarksCtrl.text.trim()
              : null,
        );
        if (ok) {
          Get.snackbar(
            'Counter Sent'.tr,
            'Counter freight of ₹@toStringAsFixed has been sent.'.trParams({'toStringAsFixed': '${val.toStringAsFixed(0)}'}),
            backgroundColor: AppColors.primaryBlue,
            colorText: Colors.white,
          );
        } else {
          Get.snackbar('Action Failed'.tr, controller.lastActionError, snackPosition: SnackPosition.TOP);
        }
      },
    );
  }

  void _promptBookingReject(
    BuildContext context,
    MarketplaceHubController controller,
    MarketplaceBookingModel booking,
  ) {
    final reasonCtrl = TextEditingController();
    Get.defaultDialog(
      title: 'Reject Booking Request'.tr,
      titleStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      contentPadding: const EdgeInsets.all(16),
      content: TextField(
        controller: reasonCtrl,
        maxLines: 2,
        decoration: InputDecoration(
          labelText: 'Reason for rejection'.tr,
          border: OutlineInputBorder(),
        ),
      ),
      textConfirm: 'Reject Request'.tr,
      textCancel: 'Cancel'.tr,
      confirmTextColor: Colors.white,
      buttonColor: const Color(0xFFDC2626),
      onConfirm: () async {
        if (booking.id == null) return;
        Get.back();
        final ok = await controller.rejectBookingRequest(
          booking.id!,
          reasonCtrl.text.trim().isNotEmpty
              ? reasonCtrl.text.trim()
              : 'Declined',
        );
        if (ok) {
          Get.snackbar(
            'Rejected'.tr,
            'Booking request rejected and capacity restored.'.tr,
            backgroundColor: const Color(0xFF991B1B),
            colorText: Colors.white,
          );
        } else {
          Get.snackbar('Action Failed'.tr, controller.lastActionError, snackPosition: SnackPosition.TOP);
        }
      },
    );
  }

  Widget _buildOfferStatusBadge(OfferStatus status) {
    Color bg = const Color(0xFFFEF3C7);
    Color fg = const Color(0xFF92400E);
    if (status == OfferStatus.ACCEPTED) {
      bg = const Color(0xFFD1FAE5);
      fg = const Color(0xFF065F46);
    } else if (status == OfferStatus.COUNTERED) {
      bg = const Color(0xFFDBEAFE);
      fg = const Color(0xFF1E40AF);
    } else if (status == OfferStatus.REJECTED ||
        status == OfferStatus.WITHDRAWN) {
      bg = const Color(0xFFFEE2E2);
      fg = const Color(0xFF991B1B);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        status.displayName.toUpperCase(),
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: fg),
      ),
    );
  }

  Widget _buildBookingStatusBadge(BookingStatus status) {
    Color bg = const Color(0xFFFEF3C7);
    Color fg = const Color(0xFF92400E);
    if (status == BookingStatus.CONFIRMED ||
        status == BookingStatus.IN_PROGRESS) {
      bg = const Color(0xFFD1FAE5);
      fg = const Color(0xFF065F46);
    } else if (status == BookingStatus.COUNTERED) {
      bg = const Color(0xFFDBEAFE);
      fg = const Color(0xFF1E40AF);
    } else if (status == BookingStatus.REJECTED ||
        status == BookingStatus.CANCELLED) {
      bg = const Color(0xFFFEE2E2);
      fg = const Color(0xFF991B1B);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        status.displayName.toUpperCase(),
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: fg),
      ),
    );
  }

  Widget _buildEmptyState({
    required String title,
    required String subtitle,
    required String buttonLabel,
    required VoidCallback onButtonTap,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: Color(0xFFF1F5F9),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.search_off_rounded,
                size: 36,
                color: Color(0xFF94A3B8),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF64748B),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: onButtonTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryBlue,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                buttonLabel,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// "Edit post" action shown under each of my editable listings in My Activity.
  Widget _editPostBar(VoidCallback onEdit) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          onPressed: onEdit,
          icon: const Icon(Icons.edit_outlined, size: 16),
          label: Text('Edit post'.tr),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.primaryBlue,
            visualDensity: VisualDensity.compact,
          ),
        ),
      ),
    );
  }

  Widget _renewBanner(MarketplaceHubController controller, int listingId, {required bool isLoad}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Row(
        children: [
          const Icon(Icons.timer_off_outlined, size: 18, color: Color(0xFF92400E)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Expired — no longer visible to others.'.tr,
              style: TextStyle(fontSize: 12.5, color: Color(0xFF92400E)),
            ),
          ),
          TextButton(
            onPressed: () async {
              final ok = await controller.renewListing(listingId, isLoad: isLoad);
              Get.snackbar(
                ok ? 'Listing Renewed'.tr : 'Could Not Renew'.tr,
                ok ? 'Your listing is live again for 72 hours.'.tr : controller.lastActionError,
                snackPosition: SnackPosition.TOP,
              );
            },
            child: Text('Renew'.tr),
          ),
        ],
      ),
    );
  }

  /// Bottom sheet with the full negotiation history of an offer.
  void _showOfferThread(
    BuildContext context,
    MarketplaceHubController controller,
    int offerId,
    NumberFormat currencyFormatter,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: FutureBuilder<List<MarketplaceOfferModel>>(
            future: controller.loadOfferThread(offerId),
            builder: (ctx, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const SizedBox(
                  height: 160,
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final thread = snap.data ?? const <MarketplaceOfferModel>[];
              if (thread.isEmpty) {
                return SizedBox(
                  height: 120,
                  child: Center(child: Text(controller.lastActionError)),
                );
              }
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Negotiation History'.tr,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(ctx).size.height * 0.6,
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: thread.length,
                      separatorBuilder: (_, __) => const Divider(height: 16),
                      itemBuilder: (_, i) {
                        final step = thread[i];
                        final byOwner = step.createdByCompanyId != null &&
                            step.createdByCompanyId == step.listingOwnerCompanyId;
                        final who = byOwner
                            ? (step.listingOwnerCompanyName ?? 'Listing owner'.tr)
                            : (step.bidderCompanyName ?? 'Bidder');
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              i == 0 ? Icons.gavel_outlined : Icons.swap_horiz,
                              size: 18,
                              color: AppColors.primaryBlue,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '@Counter by @who'.trParams({'Counter': '${i == 0 ? 'Bid' : 'Counter'}', 'who': '$who'}),
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                                  ),
                                  if (step.remarks != null && step.remarks!.isNotEmpty)
                                    Text(
                                      step.remarks!,
                                      style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                                    ),
                                  Text(
                                    step.status.name,
                                    style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              currencyFormatter.format(step.offeredAmount),
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// Lists saved searches; tapping one applies it, the bin deletes it.
  void _showSavedSearchesSheet(BuildContext context, MarketplaceHubController controller) {
    controller.fetchSavedSearches();
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Obx(() {
            final items = controller.savedSearches;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Saved Searches & Alerts'.tr,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Set a filter, then tap the bell in the filter bar to save it. '
                  "We'll notify you when a matching listing is posted.",
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 12),
                if (items.isEmpty)
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text('No saved searches yet.'.tr)),
                  )
                else
                  ...items.map(
                    (search) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        search.searchType == 'TRUCK'
                            ? Icons.local_shipping_outlined
                            : Icons.inventory_2_outlined,
                        color: AppColors.primaryBlue,
                      ),
                      title: Text(search.label, style: const TextStyle(fontSize: 14)),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        controller.applySavedSearch(search);
                      },
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626)),
                        tooltip: 'Delete'.tr,
                        onPressed: search.id == null
                            ? null
                            : () => controller.deleteSavedSearch(search.id!),
                      ),
                    ),
                  ),
              ],
            );
          }),
        ),
      ),
    );
  }

  Widget _buildErrorState(MarketplaceHubController controller) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.cloud_off, size: 48, color: Color(0xFFEF4444)),
            const SizedBox(height: 12),
            Text(
              controller.errorMessage.value,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: Color(0xFF475569)),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: controller.fetchMarketplaceFeed,
              child: Text('Try Again'.tr),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPostFloatingButton(
    BuildContext context,
    MarketplaceHubController controller,
  ) {
    return Obx(
      () => CollapsiblePostButton(
        collapsed: controller.postButtonCollapsed.value,
        onPressed: () => _showPostChoiceSheet(context, controller),
        onExpand: () => controller.postButtonCollapsed.value = false,
      ),
    );
  }

  void _showPostChoiceSheet(
    BuildContext context,
    MarketplaceHubController controller,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'What would you like to post?'.tr,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primaryBlueLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.inventory_2_outlined,
                  color: AppColors.primaryBlue,
                ),
              ),
              title: Text(
                'Post a Load (Freight Demand)'.tr,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: Text(
                'I have goods to transport and need a truck'.tr,
                style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
              onTap: () async {
                Get.back();
                final created = await Get.to(
                  () => const CreateLoadPostScreen(),
                );
                if (created == true) {
                  // Jump to Find Loads so the new post (tagged "Your post") is visible.
                  controller.currentTabIndex.value = 0;
                  controller.fetchLoads();
                  controller.fetchMyActivity();
                }
              },
            ),
            const Divider(height: 1),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.local_shipping_outlined,
                  color: Color(0xFF059669),
                ),
              ),
              title: Text(
                'Post Truck Availability'.tr,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: Text(
                'I have an empty or returning truck looking for loads'.tr,
                style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
              onTap: () async {
                Get.back();
                final created = await Get.to(
                  () => const CreateTruckPostScreen(),
                );
                if (created == true) {
                  controller.currentTabIndex.value = 1;
                  controller.fetchTrucks();
                  controller.fetchMyActivity();
                }
              },
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  String _filterDescription(MarketplaceHubController controller) {
    final parts = <String>[];
    if (controller.filterOrigin.value != null)
      parts.add('From @value'.trParams({'value': '${controller.filterOrigin.value}'}));
    if (controller.filterDestination.value != null)
      parts.add('To @value'.trParams({'value': '${controller.filterDestination.value}'}));
    if (controller.filterCargoType.value != null)
      parts.add(controller.filterCargoType.value!.displayName);
    return parts.join(', ');
  }
}

/// My Activity: tabs with counts that the user can tap or swipe between.
class _MyActivityTabs extends StatefulWidget {
  final MarketplaceHubController controller;
  final Widget Function(BuildContext context, int index) pageBuilder;

  const _MyActivityTabs({required this.controller, required this.pageBuilder});

  @override
  State<_MyActivityTabs> createState() => _MyActivityTabsState();
}

class _MyActivityTabsState extends State<_MyActivityTabs> with SingleTickerProviderStateMixin {
  static const _count = 5;
  late final TabController _tabs;
  Worker? _sync;

  MarketplaceHubController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: _count, vsync: this, initialIndex: c.activitySubTabIndex.value.clamp(0, _count - 1));
    _tabs.addListener(() {
      if (!_tabs.indexIsChanging && c.activitySubTabIndex.value != _tabs.index) {
        c.setActivitySubTab(_tabs.index);
      }
    });
    // Another screen (or a notification) may pick the tab through the controller.
    _sync = ever<int>(c.activitySubTabIndex, (i) {
      if (mounted && i != _tabs.index && i >= 0 && i < _count) _tabs.animateTo(i);
    });
  }

  @override
  void dispose() {
    _sync?.dispose();
    _tabs.dispose();
    super.dispose();
  }

  Tab _tab(String key, String label, IconData icon, int count, {int alert = 0}) {
    return Tab(
      key: ValueKey('activity-tab-$key'),
      height: 44,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17),
          const SizedBox(width: 6),
          Text(label),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: alert > 0 ? const Color(0xFFEF4444) : const Color(0xFFE2E8F0),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '${alert > 0 ? alert : count}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: alert > 0 ? Colors.white : const Color(0xFF475569),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Material(
          color: Colors.white,
          child: Obx(() {
            final received = c.incomingBookings.where((b) => !c.isOngoing(b)).length +
                c.incomingOffers.where((o) => o.status != OfferStatus.COUNTERED).length;
            final sent = c.myOutgoingBookings.where((b) => !c.isOngoing(b)).length;
            final bids = c.myBids.where((o) => o.status != OfferStatus.COUNTERED).length;
            return TabBar(
              controller: _tabs,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelColor: AppColors.primaryBlue,
              unselectedLabelColor: const Color(0xFF64748B),
              labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
              unselectedLabelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              indicatorColor: AppColors.primaryBlue,
              indicatorWeight: 3,
              dividerColor: const Color(0xFFE2E8F0),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              tabs: [
                _tab('ongoing', 'Ongoing'.tr, Icons.local_shipping_outlined, c.ongoingBookings.length),
                _tab('received', 'Received'.tr, Icons.move_to_inbox_outlined, received, alert: c.pendingIncomingCount),
                _tab('bids', 'Bids sent'.tr, Icons.gavel_outlined, bids, alert: c.bidsAwaitingMeCount),
                _tab('requests', 'Requests sent'.tr, Icons.outbox_outlined, sent),
                _tab('posts', 'My posts'.tr, Icons.list_alt_outlined, c.myLoads.length + c.myTrucks.length),
              ],
            );
          }),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: [for (var i = 0; i < _count; i++) Builder(builder: (ctx) => widget.pageBuilder(ctx, i))],
          ),
        ),
      ],
    );
  }
}

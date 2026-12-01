import 'package:cargo_setu/services/session_service.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../models/marketplace_chat_model.dart';
import '../services/marketplace_service.dart';

/// Screen for marketplace negotiation and communication between shippers & transporters.
/// Zero internal database primary key exposure.
class MarketplaceChatScreen extends StatefulWidget {
  final int? conversationId;
  final String title;
  final MarketplaceService? service;
  final List<ChatMessageModel>? initialMessages;
  final String? currentUserName;

  const MarketplaceChatScreen({
    super.key,
    this.conversationId,
    this.title = 'Marketplace Communication',
    this.service,
    this.initialMessages,
    this.currentUserName,
  });

  @override
  State<MarketplaceChatScreen> createState() => _MarketplaceChatScreenState();
}

class _MarketplaceChatScreenState extends State<MarketplaceChatScreen> {
  late final MarketplaceService _service;
  final _textController = TextEditingController();
  final _scrollController = ScrollController();

  bool _isLoading = true;
  List<ChatMessageModel> _messages = [];
  List<ChatConversationModel> _conversations = [];
  int? _activeConversationId;
  /// Company name shown in the app bar while a conversation is open from the list.
  String? _activeTitle;

  String? get _currentStaffName {
    if (widget.currentUserName != null &&
        widget.currentUserName!.trim().isNotEmpty) {
      return widget.currentUserName!.trim();
    }
    if (Get.isRegistered<SessionService>()) {
      final name = Get.find<SessionService>().currentUserName.value.trim();
      if (name.isNotEmpty) return name;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? MarketplaceService();
    _activeConversationId = widget.conversationId;
    if (widget.initialMessages != null) {
      _messages = List<ChatMessageModel>.from(widget.initialMessages!);
      _isLoading = false;
    } else {
      _initChat();
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _initChat() async {
    setState(() => _isLoading = true);
    if (_activeConversationId != null) {
      await _loadMessages(_activeConversationId!);
    } else {
      await _loadConversations();
    }
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _loadConversations() async {
    final list = await _service.getConversations();
    if (mounted) {
      setState(() => _conversations = list);
    }
  }

  Future<void> _loadMessages(int convoId) async {
    int? staffId;
    if (Get.isRegistered<SessionService>()) {
      final id = Get.find<SessionService>().currentStaffId.value;
      if (id > 0) staffId = id;
    }
    final msgs = await _service.getMessages(convoId, currentStaffId: staffId);
    if (mounted) {
      setState(() => _messages = msgs);
      _scrollToBottom();
      _service.markMessagesAsRead(convoId);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage() async {
    final text = _textController.text.trim();
    if (text.isEmpty || _activeConversationId == null) return;

    _textController.clear();
    final success = await _service.sendMessage(_activeConversationId!, text);
    if (success) {
      _loadMessages(_activeConversationId!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isConversationView = _activeConversationId != null;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF0F172A)),
          onPressed: () {
            if (_activeConversationId != null &&
                widget.conversationId == null) {
              setState(() {
                _activeConversationId = null;
                _activeTitle = null;
              });
              _loadConversations();
            } else {
              Get.back();
            }
          },
        ),
        title: Text(
          _activeConversationId != null && _activeTitle != null ? _activeTitle! : widget.title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: const Color(0xFFE2E8F0), height: 1),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : isConversationView
          ? _buildMessageThread()
          : _buildConversationList(),
    );
  }

  Widget _buildConversationList() {
    if (_conversations.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  color: Color(0xFFF1F5F9),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.chat_bubble_outline,
                  size: 40,
                  color: Color(0xFF94A3B8),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'No Conversations Yet',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E293B),
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Direct negotiations and booking inquiries will appear here.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _conversations.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final convo = _conversations[index];
        final isLoad = convo.listingType == 'LOAD_POST';
        final context2 = [
          if (convo.contextTitle != null) convo.contextTitle!,
          if (convo.contextRoute != null) convo.contextRoute!,
        ].join(' · ');
        final when = DateTime.tryParse(convo.lastMessageAt ?? '');
        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: convo.unreadCount > 0 ? const Color(0xFFBFDBFE) : const Color(0xFFE2E8F0),
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              if (convo.id != null) {
                setState(() {
                  _activeConversationId = convo.id;
                  _activeTitle = convo.displayName;
                });
                _loadMessages(convo.id!);
              }
            },
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    backgroundColor: const Color(0xFFEFF6FF),
                    child: Icon(
                      convo.listingType == null
                          ? Icons.business
                          : (isLoad ? Icons.inventory_2_outlined : Icons.local_shipping_outlined),
                      color: const Color(0xFF2563EB),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                convo.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ),
                            if (when != null)
                              Text(
                                DateFormat('dd MMM, h:mm a').format(when.toLocal()),
                                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                              ),
                          ],
                        ),
                        if (context2.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            context2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF2563EB),
                            ),
                          ),
                        ],
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                convo.lastMessage?.trim().isNotEmpty == true
                                    ? convo.lastMessage!.trim()
                                    : 'No messages yet',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: const Color(0xFF475569),
                                  fontWeight: convo.unreadCount > 0 ? FontWeight.w700 : FontWeight.w400,
                                ),
                              ),
                            ),
                            if (convo.unreadCount > 0)
                              Container(
                                margin: const EdgeInsets.only(left: 8),
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF2563EB),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '${convo.unreadCount}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildMessageThread() {
    return Column(
      children: [
        Expanded(
          child: _messages.isEmpty
              ? const Center(
                  child: Text(
                    'No messages yet. Send a greeting to start.',
                    style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                  ),
                )
              : ListView.separated(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: _messages.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final msg = _messages[index];
                    return _buildMessageBubble(msg);
                  },
                ),
        ),
        _buildInputBar(),
      ],
    );
  }

  Widget _buildMessageBubble(ChatMessageModel msg) {
    final isMe = msg.isMe;
    final senderHeader = msg.senderDisplayHeader(
      currentUserName: _currentStaffName,
    );

    return Align(
      key: ValueKey(
        'chat_bubble_${msg.id ?? msg.hashCode}_${isMe ? "me" : "other"}',
      ),
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: isMe
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 3, left: 4, right: 4),
            child: Text(
              senderHeader,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: isMe ? AppColors.primaryBlue : const Color(0xFF475569),
              ),
            ),
          ),
          Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.76,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isMe ? AppColors.primary : Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(12),
                topRight: const Radius.circular(12),
                bottomLeft: Radius.circular(isMe ? 12 : 2),
                bottomRight: Radius.circular(isMe ? 2 : 12),
              ),
              border: isMe ? null : Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x05000000),
                  offset: Offset(0, 1),
                  blurRadius: 3,
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: isMe
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                Text(
                  msg.message,
                  style: TextStyle(
                    fontSize: 14,
                    color: isMe ? Colors.white : const Color(0xFF0F172A),
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 4),
                if (msg.sentAt != null)
                  Text(
                    DateFormat(
                      'hh:mm a',
                    ).format(DateTime.tryParse(msg.sentAt!) ?? DateTime.now()),
                    style: TextStyle(
                      fontSize: 11,
                      color: isMe ? Colors.white70 : const Color(0xFF94A3B8),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      padding: EdgeInsets.only(
        left: 12,
        right: 12,
        top: 8,
        bottom: MediaQuery.of(context).padding.bottom + 8,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _textController,
              decoration: InputDecoration(
                hintText: 'Type your message...',
                hintStyle: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFF94A3B8),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: const BorderSide(
                    color: AppColors.primary,
                    width: 1.5,
                  ),
                ),
              ),
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendMessage(),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            decoration: const BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: const Icon(Icons.send, color: Colors.white, size: 18),
              onPressed: _sendMessage,
            ),
          ),
        ],
      ),
    );
  }
}

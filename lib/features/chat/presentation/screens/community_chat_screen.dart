import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import 'package:animate_do/animate_do.dart';
import 'package:provider/provider.dart';
import '../providers/chat_provider.dart';
import '../../data/models/chat_room_model.dart';
import 'chat_room_details_screen.dart';
import 'package:exim_lab/core/navigation/app_navigator.dart';

class CommunityChatScreen extends StatefulWidget {
  final bool showBackButton;
  const CommunityChatScreen({super.key, this.showBackButton = true});

  @override
  State<CommunityChatScreen> createState() => _CommunityChatScreenState();
}

class _CommunityChatScreenState extends State<CommunityChatScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ChatProvider>().fetchRooms();
    });
  }

  @override
  Widget build(BuildContext context) {
    final chatProvider = context.watch<ChatProvider>();
    final rooms = chatProvider.rooms;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        automaticallyImplyLeading: widget.showBackButton,
        title: const Text(
          'Community Hub',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        centerTitle: true,
      ),
      body: Column(
        children: [
          _buildInfoBanner(),
          Expanded(
            child: chatProvider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : chatProvider.error != null
                    ? _buildErrorState(chatProvider.error!)
                    : _buildRoomsList(rooms, chatProvider),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoBanner() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(4.w),
      margin: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        color: const Color(0xFF030E30),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF030E30).withValues(alpha: 0.2),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.security_rounded, color: Color(0xFFFFD700), size: 30),
          SizedBox(width: 4.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Privacy First Community',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
                Text(
                  'Your profile & number are 100% hidden from others.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoomsList(List<ChatRoom> rooms, ChatProvider chatProvider) {
    if (rooms.isEmpty) {
      return const Center(child: Text('No active communities found.'));
    }

    return ListView.builder(
      padding: EdgeInsets.symmetric(horizontal: 4.w),
      itemCount: rooms.length,
      itemBuilder: (context, index) {
        final room = rooms[index];
        return FadeInUp(
          duration: const Duration(milliseconds: 500),
          delay: Duration(milliseconds: (index < 6 ? index : 5) * 50),
          child: _buildRoomCard(room, chatProvider),
        );
      },
    );
  }

  Widget _buildRoomCard(ChatRoom room, ChatProvider chatProvider) {
    return Container(
      margin: EdgeInsets.only(bottom: 2.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: chatProvider.isJoining
              ? null
              : () async {
                  if (room.isJoined) {
                    AppNavigator.push(
                      context,
                      ChatRoomDetailsScreen(room: room),
                    );
                  } else {
                    // 🛡️ Trigger join flow
                    final success =
                        await context.read<ChatProvider>().joinRoom(room.id);
                    if (success && mounted) {
                      AppNavigator.push(
                        context,
                        ChatRoomDetailsScreen(room: room),
                      );
                    } else if (mounted) {
                      final error = context.read<ChatProvider>().error;
                      if (error != null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(error),
                            backgroundColor: Colors.red,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    }
                  }
                },
          child: Padding(
            padding: EdgeInsets.all(4.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: room.color.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(room.icon, color: room.color, size: 24),
                    ),
                    SizedBox(width: 4.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                room.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 17,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              const Spacer(),
                              if (room.isJoined)
                                _buildJoinedBadge()
                              else if (room.isActive)
                                _buildStatusBadge(),
                            ],
                          ),
                          const SizedBox(height: 2),
                          _buildTag(
                              room.category.name.toUpperCase(), room.color),
                        ],
                      ),
                    ),
                  ],
                ),
                if (room.description.isNotEmpty) ...[
                  SizedBox(height: 1.5.h),
                  Text(
                    room.description,
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 13,
                      height: 1.3,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                SizedBox(height: 2.h),
                Divider(color: Colors.black.withValues(alpha: 0.05), height: 1),
                SizedBox(height: 1.5.h),
                Row(
                  children: [
                    Text(
                      'ACTIVE DISCUSSION',
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontWeight: FontWeight.w900,
                        fontSize: 9,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const Spacer(),
                    if (chatProvider.joiningRoomId == room.id)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Color(0xFF1E5FFF)),
                        ),
                      )
                    else ...[
                      Text(
                        room.isJoined ? 'ENTER HUB' : 'JOIN HUB',
                        style: TextStyle(
                          color: room.isJoined
                              ? const Color(0xFF00C853)
                              : const Color(0xFF1E5FFF),
                          fontWeight: FontWeight.w900,
                          fontSize: 10.sp,
                          letterSpacing: 0.5,
                        ),
                      ),
                      SizedBox(width: 2.w),
                      Icon(
                        room.isJoined
                            ? Icons.login_rounded
                            : Icons.arrow_forward_rounded,
                        color: room.isJoined
                            ? const Color(0xFF00C853)
                            : const Color(0xFF1E5FFF),
                        size: 16,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF00C853).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: Color(0xFF00C853),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          const Text(
            'LIVE',
            style: TextStyle(
              color: Color(0xFF00C853),
              fontSize: 8,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildJoinedBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF1E5FFF).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: const [
          Icon(Icons.verified_user_rounded, color: Color(0xFF1E5FFF), size: 10),
          SizedBox(width: 4),
          Text(
            'MEMBER',
            style: TextStyle(
              color: Color(0xFF1E5FFF),
              fontSize: 8,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  Widget _buildErrorState(String error) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline_rounded, color: Colors.red, size: 48),
          const SizedBox(height: 16),
          Text('Failed to load rooms\n$error', textAlign: TextAlign.center),
          TextButton(
            onPressed: () => context.read<ChatProvider>().fetchRooms(),
            child: const Text('Try Again'),
          ),
        ],
      ),
    );
  }
}

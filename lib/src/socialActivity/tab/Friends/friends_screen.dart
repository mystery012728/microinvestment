import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'friends_provider.dart';
import 'friends_model.dart';
import '../../chat/chats_screen.dart';

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> with AutomaticKeepAliveClientMixin {
  final TextEditingController _searchController = TextEditingController();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<FriendsProvider>().initializeListener();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Consumer<FriendsProvider>(
      builder: (context, provider, child) {
        if (provider.currentUser == null) {
          return Center(
            child: Text(
              'Please log in to view friends',
              style: TextStyle(fontSize: 16.sp),
            ),
          );
        }

        return Column(
          children: [
            // Search Bar
            Container(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outline.withOpacity(0.3),
                ),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (value) {
                  provider.updateSearchQuery(value);
                },
                style: TextStyle(fontSize: 16.sp),
                decoration: InputDecoration(
                  hintText: 'Search friends...',
                  hintStyle: TextStyle(fontSize: 15.sp),
                  prefixIcon: Icon(
                    Icons.search,
                    color: Theme.of(context).colorScheme.primary,
                    size: 24.sp,
                  ),
                  suffixIcon: provider.searchQuery.isNotEmpty
                      ? IconButton(
                    icon: Icon(Icons.clear, size: 22.sp),
                    onPressed: () {
                      _searchController.clear();
                      provider.updateSearchQuery('');
                    },
                  )
                      : null,
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 16.w,
                    vertical: 14.h,
                  ),
                ),
              ),
            ),
            SizedBox(height: 16.h),
            // Friends List
            Expanded(
              child: provider.isLoading
                  ? _buildLoadingWidget()
                  : provider.filteredFriends.isEmpty
                  ? _buildEmptyWidget(isFiltered: provider.searchQuery.isNotEmpty)
                  : ListView.separated(
                itemCount: provider.filteredFriends.length,
                separatorBuilder: (context, index) => SizedBox(height: 10.h),
                itemBuilder: (context, index) {
                  final friend = provider.filteredFriends[index];
                  return _buildFriendCard(friend, provider);
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildFriendCard(FriendModel friend, FriendsProvider provider) {
    return InkWell(
      onTap: () => _navigateToChat(friend.friendId, friend.friendUsername),
      borderRadius: BorderRadius.circular(12.r),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(
            color: Theme.of(context).colorScheme.outline.withOpacity(0.2),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8.r,
              offset: Offset(0, 2.h),
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.all(12.w),
          child: Row(
            children: [
              CircleAvatar(
                radius: 28.r,
                backgroundColor: Theme.of(context).colorScheme.primary,
                backgroundImage: provider.getFriendProfileImage(friend.friendId),
                child: provider.getFriendProfileImage(friend.friendId) == null
                    ? Text(
                  friend.friendUsername.isNotEmpty ? friend.friendUsername[0].toUpperCase() : 'F',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 20.sp,
                  ),
                )
                    : null,
              ),
              SizedBox(width: 14.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      friend.friendUsername,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 17.sp,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      friend.lastMessage,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                        fontSize: 14.sp,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 12.w),
              if (friend.unreadCount > 0)
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Text(
                    friend.unreadCount.toString(),
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13.sp,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _navigateToChat(String friendId, String friendUsername) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatScreen(
          friendId: friendId,
          friendUsername: friendUsername,
        ),
      ),
    );
  }

  Widget _buildLoadingWidget() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          width: 40.w,
          height: 40.h,
          child: CircularProgressIndicator(
            color: Theme.of(context).colorScheme.primary,
            strokeWidth: 3.w,
          ),
        ),
        SizedBox(height: 16.h),
        Text(
          'Loading friends...',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            fontSize: 15.sp,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyWidget({bool isFiltered = false}) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          isFiltered ? Icons.search_off : Icons.group_outlined,
          size: 64.sp,
          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
        ),
        SizedBox(height: 16.h),
        Text(
          isFiltered ? 'No friends found' : 'No Friends Yet',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            fontSize: 18.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(height: 10.h),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 20.w),
          child: Text(
            isFiltered
                ? 'Try adjusting your search criteria'
                : 'Start adding friends to build your network!',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
              fontSize: 14.sp,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}

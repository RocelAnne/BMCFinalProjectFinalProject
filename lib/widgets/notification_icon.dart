import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ecommerce_app/screens/notifications_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class NotificationIcon extends StatelessWidget {
  const NotificationIcon({super.key});

  @override
  Widget build(BuildContext context) {
    final User? user = FirebaseAuth.instance.currentUser;

    // If no user is logged in, show nothing
    if (user == null) return const SizedBox();

    // StreamBuilder that listens to unread notifications for this user
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('notifications')
          .where('userId', isEqualTo: user.uid)
          .where('isRead', isEqualTo: false) // Only unread
          .snapshots(),
      builder: (context, snapshot) {
        // Check if there are unread notifications
        bool hasUnread = snapshot.hasData && snapshot.data!.docs.isNotEmpty;

        return Badge(
          isLabelVisible: hasUnread,
          smallSize: 8, // optional: adjust the dot size
          child: IconButton(
            icon: const Icon(Icons.notifications_outlined),
            tooltip: 'Notifications',
            onPressed: () {
              // Navigate to the NotificationsScreen
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const NotificationsScreen(),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'booking_screen.dart';

class HomeScreen extends StatefulWidget {
  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  TabController? _tabController;
  Set<String> favoriteIds = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  void _toggleFavorite(String turfId) {
    setState(() {
      if (favoriteIds.contains(turfId)) {
        favoriteIds.remove(turfId);
      } else {
        favoriteIds.add(turfId);
      }
    });
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          "Turf Booking", 
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 22,
            letterSpacing: 0.5,
          )
        ),
        elevation: 0,
        backgroundColor: Theme.of(context).primaryColor,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelStyle: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
          tabs: [
            Tab(text: "All Turfs"),
            Tab(text: "Favorites"),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildTurfList(false),
          _buildTurfList(true),
        ],
      ),
    );
  }

  Widget _buildTurfList(bool favoritesOnly) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('turfs').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          print("Firestore Error: ${snapshot.error}");
          return Center(child: Text("Error loading turfs"));
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(child: CircularProgressIndicator());
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          print("No turf data found in Firestore.");
          return Center(
            child: Text(
              "No turfs found.",
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
          );
        }

        var turfs = snapshot.data!.docs;
        print("Fetched ${turfs.length} turfs from Firestore.");

        // Filter favorites if needed
        if (favoritesOnly) {
          turfs = turfs.where((doc) => favoriteIds.contains(doc.id)).toList();
          if (turfs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.favorite_border, size: 60, color: Colors.grey[400]),
                  SizedBox(height: 16),
                  Text(
                    "No favorite turfs yet",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    "Add some by tapping the heart icon",
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            );
          }
        }

        DateTime now = DateTime.now();
        DateTime thirtyDaysAgo = now.subtract(Duration(days: 30));

        // Sorting turfs based on distance from user (Dummy location: Mumbai)
        turfs.sort((a, b) {
          var turfDataA = a.data() as Map<String, dynamic>;
          var turfDataB = b.data() as Map<String, dynamic>;

          double latA = turfDataA['latitude']?.toDouble() ?? 0.0;
          double lonA = turfDataA['longitude']?.toDouble() ?? 0.0;
          double latB = turfDataB['latitude']?.toDouble() ?? 0.0;
          double lonB = turfDataB['longitude']?.toDouble() ?? 0.0;

          double distanceA = Geolocator.distanceBetween(19.0760, 72.8777, latA, lonA);
          double distanceB = Geolocator.distanceBetween(19.0760, 72.8777, latB, lonB);

          return distanceA.compareTo(distanceB);
        });

        return Padding(
          padding: const EdgeInsets.all(12.0),
          child: GridView.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 0.75, // Adjusted for taller cards to fit more content
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: turfs.length,
            itemBuilder: (context, index) {
              var turfDoc = turfs[index];
              var turfData = turfDoc.data() as Map<String, dynamic>;
              String turfId = turfDoc.id;

              // ✅ Handling missing values
              String turfName = turfData['name'] ?? "Unnamed Turf";
              String location = turfData['location'] ?? "Location Unknown";
              String imageUrl = turfData['image'] ?? "";
              bool isNew = turfData['opening_date'] != null &&
                  (turfData['opening_date'] as Timestamp).toDate().isAfter(thirtyDaysAgo);

              return _buildTurfCard(context, turfId, turfName, location, imageUrl, isNew);
            },
          ),
        );
      },
    );
  }

  Widget _buildTurfCard(BuildContext context, String turfId, String turfName, 
                        String location, String imageUrl, bool isNew) {
    bool isFavorite = favoriteIds.contains(turfId);
    
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => BookingScreen(turfId: turfId)),
        );
      },
      child: Card(
        elevation: 4,
        shadowColor: Colors.black38,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image section with favorite button
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                  child: imageUrl.isNotEmpty
                      ? Image.network(
                          imageUrl,
                          height: 150, // Increased height for better visibility
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => 
                              Container(
                                height: 100,
                                color: Colors.grey[300],
                                child: Center(
                                  child: Icon(Icons.sports_soccer, size: 60, color: Colors.grey[600]),
                                ),
                              ),
                        )
                      : Container(
                          height: 150,
                          color: Colors.grey[300],
                          child: Center(
                            child: Icon(Icons.sports_soccer, size: 60, color: Colors.grey[600]),
                          ),
                        ),
                ),
                if (isNew)
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.green,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black26,
                            blurRadius: 4,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Text(
                        "NEW",
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: GestureDetector(
                    onTap: () => _toggleFavorite(turfId),
                    child: Container(
                      padding: EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.9),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black26,
                            blurRadius: 4,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Icon(
                        isFavorite ? Icons.favorite : Icons.favorite_border,
                        color: isFavorite ? Colors.red : Colors.grey[700],
                        size: 22,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            // Content section
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      turfName,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        letterSpacing: 0.3,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(Icons.location_on, size: 14, color: Theme.of(context).primaryColor.withOpacity(0.7)),
                        SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            location,
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey[700],
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8),
                    // Slot availability
                    FutureBuilder<DocumentSnapshot>(
                      future: FirebaseFirestore.instance.collection('turfs').doc(turfId).get(),
                      builder: (context, slotSnapshot) {
                        if (slotSnapshot.connectionState == ConnectionState.waiting) {
                          return Text(
                            "Loading slots...", 
                            style: TextStyle(
                              fontSize: 30,
                              fontStyle: FontStyle.italic,
                            )
                          );
                        }
                        if (!slotSnapshot.hasData || !slotSnapshot.data!.exists) {
                          return Text(
                            "No slots available", 
                            style: TextStyle(
                              fontSize: 30,
                              color: Colors.red[300],
                              fontWeight: FontWeight.w500,
                            )
                          );
                        }

                        var turfSlotData = slotSnapshot.data!.data() as Map<String, dynamic>;
                        List<dynamic> slots = turfSlotData['available_slots'] ?? [];

                        if (slots.isEmpty) {
                          return Text(
                            "No slots available today", 
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.red[400],
                              fontWeight: FontWeight.w500,
                            )
                          );
                        }

                        // Show only up to 2 slots as a preview
                        List<String> displayedSlots = slots.take(3).map((s) => s.toString()).toList();
                        return Container(
                          padding: EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                          decoration: BoxDecoration(
                            color: Colors.green.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.access_time, size: 12, color: Colors.green[700]),
                              SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  "${displayedSlots.join(', ')}${slots.length > 3 ? '...' : ''}",
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.green[700],
                                    fontWeight: FontWeight.w500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            // Book button
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: Theme.of(context).primaryColor,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(16)),
                boxShadow: [
                  BoxShadow(
                    color: Theme.of(context).primaryColor.withOpacity(0.3),
                    blurRadius: 4,
                    offset: Offset(0, -2),
                  ),
                ],
              ),
              child: TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => BookingScreen(turfId: turfId)),
                  );
                },
                style: TextButton.styleFrom(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(16)),
                  ),
                ),
                child: Text(
                  "BOOK NOW",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
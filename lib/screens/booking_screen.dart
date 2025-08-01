import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class BookingScreen extends StatefulWidget {
  final String turfId;
  BookingScreen({required this.turfId});

  @override
  _BookingScreenState createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  DateTime? selectedDate = DateTime.now();
  String? selectedTime;
  int selectedDuration = 1;
  List<String> availableSlots = [];
  double turfPricePerHour = 500.0;
  bool isLoading = false;
  String? bookingId;

  // Wallet Variables
  double walletBalance = 0.0;
  bool useWallet = false;

  @override
  void initState() {
    super.initState();
    fetchAvailableSlots();
    fetchWalletBalance();
  }

  // Fetch available slots and price per hour from Firestore
  void fetchAvailableSlots() async {
    try {
      var turfDoc = await FirebaseFirestore.instance.collection('turfs').doc(widget.turfId).get();
      if (turfDoc.exists) {
        Map<String, dynamic>? turfData = turfDoc.data();
        setState(() {
          availableSlots = List<String>.from(turfData?['available_slots'] ?? []);
          turfPricePerHour = (turfData?['price_per_hour'] ?? 500.0).toDouble();
        });
      }
    } catch (e) {
      print("❌ Error fetching slots: $e");
    }
  }

  // Fetch user's wallet balance (real-time updates)
  void fetchWalletBalance() {
    try {
      String userId = FirebaseAuth.instance.currentUser!.uid;
      FirebaseFirestore.instance.collection('users').doc(userId).snapshots().listen((snapshot) {
        if (snapshot.exists) {
          Map<String, dynamic>? userData = snapshot.data();
          setState(() {
            walletBalance = (userData?['wallet_balance'] ?? 0.0).toDouble();
          });
        }
      });
    } catch (e) {
      print("❌ Error fetching wallet balance: $e");
    }
  }

  void addFundsToWallet(double amount) async {
  try {
    String userId = FirebaseAuth.instance.currentUser!.uid;
    DocumentReference userRef = FirebaseFirestore.instance.collection('users').doc(userId);

    DocumentSnapshot snapshot = await userRef.get();

    if (!snapshot.exists) {
      // If user document does not exist, create it with initial wallet balance
      await userRef.set({'wallet_balance': amount});
    } else {
      // If document exists, update wallet balance
      double currentBalance = (snapshot.data() as Map<String, dynamic>)['wallet_balance'] ?? 0.0;
      await userRef.update({'wallet_balance': currentBalance + amount});
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("✅ ₹$amount added to wallet!")),
    );
  } catch (e) {
    print("❌ Error adding funds: $e");
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("❌ Failed to add funds. Please try again.")),
    );
  }
}



  // Calculate total amount based on duration
  double getTotalAmount() => selectedDuration * turfPricePerHour;

  // Confirm Booking
  void confirmBooking() async {
    if (selectedDate == null || selectedTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("❗ Please select a date and time slot.")),
      );
      return;
    }

    setState(() => isLoading = true);
    try {
      String userId = FirebaseAuth.instance.currentUser!.uid;
      bookingId = FirebaseFirestore.instance.collection('bookings').doc().id;
      double totalAmount = getTotalAmount();
      double remainingAmount = totalAmount;

      if (useWallet) {
        if (walletBalance >= totalAmount) {
          remainingAmount = 0; // Fully paid by wallet
          await FirebaseFirestore.instance.collection('users').doc(userId).update({
            'wallet_balance': walletBalance - totalAmount,
          });
        } else {
          remainingAmount = totalAmount - walletBalance;
          await FirebaseFirestore.instance.collection('users').doc(userId).update({
            'wallet_balance': 0, // Empty wallet
          });
        }
      }

      // Store booking details
      await FirebaseFirestore.instance.collection('bookings').doc(bookingId).set({
        'turfId': widget.turfId,
        'userId': userId,
        'date': "${selectedDate!.day}-${selectedDate!.month}-${selectedDate!.year}",
        'time': selectedTime,
        'duration': selectedDuration,
        'amount': totalAmount,
        'wallet_used': totalAmount - remainingAmount,
        'remaining_amount': remainingAmount,
        'status': 'confirmed',
      });

       // Remove booked slot from available slots
      await FirebaseFirestore.instance.collection('turfs').doc(widget.turfId).update({
        'available_slots': FieldValue.arrayRemove([selectedTime]),
      });

      setState(() => isLoading = false);

      // Show success message
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text("✅ Booking Successful"),
          content: Text(
            "📅 Date: **${selectedDate!.day}-${selectedDate!.month}-${selectedDate!.year}**\n"
            "⏰ Time: **$selectedTime**\n"
            "⏳ Duration: **$selectedDuration hour(s)**\n"
            "💰 Wallet Used: ₹${totalAmount - remainingAmount}\n"
            "${remainingAmount > 0 ? '💳 Remaining Amount to be Paid: ₹$remainingAmount' : '✅ Fully Paid via Wallet'}",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text("OK"),
            ),
          ],
        ),
      );
    } catch (e) {
      print("❌ Error booking: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("❌ Booking failed. Please try again.")),
      );
      setState(() => isLoading = false);
    }
  }

  // Get booked slots based on start time and duration
  List<String> getBookedSlots(String startTime, int duration) {
    int startHour = int.parse(startTime.split(":")[0]);
    List<String> bookedSlots = [];
    for (int i = 0; i < duration; i++) {
      bookedSlots.add("${startHour + i}:00");
    }
    return bookedSlots;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Book Turf")),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Text("💰 Wallet Balance: ₹$walletBalance", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green)),
            SizedBox(height: 10),

            Text("Select Date", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ElevatedButton(
              onPressed: () async {
                DateTime? pickedDate = await showDatePicker(
                  context: context,
                  initialDate: selectedDate!,
                  firstDate: DateTime.now(),
                  lastDate: DateTime(2026),
                );
                if (pickedDate != null) setState(() => selectedDate = pickedDate);
              },
              child: Text("${selectedDate!.day}-${selectedDate!.month}-${selectedDate!.year}"),
            ),
            SizedBox(height: 10),

            Text("Available Time Slots", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            DropdownButton<String>(
              value: selectedTime,
              hint: Text("Select Time Slot"),
              items: availableSlots.map((slot) => DropdownMenuItem(value: slot, child: Text(slot))).toList(),
              onChanged: (value) => setState(() => selectedTime = value),
            ),
            SizedBox(height: 10),

              Text("Select Duration (Hours)"),
            DropdownButton<int>(
              value: selectedDuration,
              items: List.generate(5, (index) => index + 1)
                  .map((value) => DropdownMenuItem(value: value, child: Text("$value hour(s)")))
                  .toList(),
              onChanged: (value) => setState(() => selectedDuration = value!),
            ),
            SizedBox(height: 10),

            Text("Total Price: ₹${getTotalAmount()}"),
            CheckboxListTile(title: Text("Use Wallet"), value: useWallet, onChanged: (value) => setState(() => useWallet = value!)),
            ElevatedButton(onPressed: () => addFundsToWallet(500.0), child: Text("➕ Add ₹500 to Wallet")),
            SizedBox(height: 20),
            ElevatedButton(onPressed: isLoading ? null : confirmBooking, child: isLoading ? CircularProgressIndicator() : Text("Book Now")),
          ],
        ),
      ),
    );
  }
}

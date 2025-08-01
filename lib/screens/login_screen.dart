import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'home_screen.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  @override
  _LoginScreenState createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _auth = FirebaseAuth.instance;

  String _problem = "";
  int _correctAnswer = 0;
  final TextEditingController _captchaController = TextEditingController();
  late Timer _timer;

  @override
  void initState() {
    super.initState();
    _generateNewProblem();
    // Regenerate CAPTCHA problem every 60 seconds
    _timer = Timer.periodic(Duration(seconds: 60), (_) {
      _generateNewProblem();
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    _captchaController.dispose();
    super.dispose();
  }

  void _generateNewProblem() {
    Random random = Random();
    var operator = random.nextInt(2) == 0 ? '+' : '-';
    if (operator == '+') {
      int num1 = random.nextInt(10) + 1;
      int num2 = random.nextInt(10) + 1;
      _problem = "$num1 + $num2";
      _correctAnswer = num1 + num2;
    } else {
      int num1 = random.nextInt(10) + 1;
      int num2 = random.nextInt(num1); // Ensures non-negative result
      _problem = "$num1 - $num2";
      _correctAnswer = num1 - num2;
    }
    _captchaController.clear();
    setState(() {});
  }

  void _login() async {
    String userAnswer = _captchaController.text;
    if (userAnswer.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Please enter the CAPTCHA answer")),
      );
      return;
    }
    int? parsedAnswer = int.tryParse(userAnswer);
    if (parsedAnswer == null || parsedAnswer != _correctAnswer) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Incorrect CAPTCHA answer")),
      );
      return;
    }
    try {
      await _auth.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => HomeScreen()),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e")),
      );
    }
  }

  // Forgot Password Function
  void _forgotPassword() async {
    String email = _emailController.text.trim();
    if (email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("❗ Please enter your registered email.")),
      );
      return;
    }

    try {
      await _auth.sendPasswordResetEmail(email: email);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("📩 Password reset link sent to $email")),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("❌ Error: $e")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Login"),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            TextField(
              controller: _emailController,
              decoration: InputDecoration(labelText: "Email"),
            ),
            TextField(
              controller: _passwordController,
              decoration: InputDecoration(labelText: "Password"),
              obscureText: true,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _forgotPassword,
                child: Text(
                  "Forgot Password?",
                  style: TextStyle(color: Colors.blue),
                ),
              ),
            ),
            SizedBox(height: 16),

            Text(
              "Please solve the following problem to verify you are human:",
            ),
            Row(
              children: [
                Text("$_problem = "),
                Container(
                  width: 50,
                  child: TextField(
                    controller: _captchaController,
                    decoration: InputDecoration(border: OutlineInputBorder()),
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            SizedBox(height: 16),

            ElevatedButton(
              onPressed: _login,
              child: Text("Login"),
            ),
            TextButton(
              onPressed: () {
                // If user doesn't have an account, go to Sign Up
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (context) => SignUpScreen()),
                );
              },
              child: Text("Don't have an account? Sign Up here"),
            ),
          ],
        ),
      ),
    );
  }
}

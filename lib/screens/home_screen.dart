import 'dart:io';
import 'package:csv/csv.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:share_plus/share_plus.dart';
import '../models/transaction.dart';
import 'add_transaction_screen.dart';

class HomeScreen extends StatelessWidget {
  final Box<TransactionModel> transactionBox = Hive.box<TransactionModel>(
    'transactions',
  );

  HomeScreen({super.key});

  double getTotalIncome() {
    double income = 0;
    for (var txn in transactionBox.values) {
      if (txn.type == "income") income += txn.amount;
    }
    return income;
  }

  double getTotalExpense() {
    double expense = 0;
    for (var txn in transactionBox.values) {
      if (txn.type == "expense") expense += txn.amount;
    }
    return expense;
  }

  double getBalance() {
    return getTotalIncome() - getTotalExpense();
  }

  // ✅ Get last 7 days spending for bar chart
  List<double> getLast7DaysExpenses() {
    final now = DateTime.now();
    List<double> dailyTotals = List.filled(7, 0.0);

    for (var txn in transactionBox.values) {
      if (txn.type == "expense") {
        final diff = now.difference(txn.date).inDays;
        if (diff >= 0 && diff < 7) {
          dailyTotals[6 - diff] += txn.amount; // index 6 = today
        }
      }
    }
    return dailyTotals;
  }

  // ✅ Group transactions by date
  Map<String, List<TransactionModel>> groupTransactionsByDate(
    List<TransactionModel> transactions,
  ) {
    Map<String, List<TransactionModel>> grouped = {};
    DateTime now = DateTime.now();

    for (var txn in transactions) {
      DateTime dateOnly = DateTime(txn.date.year, txn.date.month, txn.date.day);

      String label;
      if (dateOnly == DateTime(now.year, now.month, now.day)) {
        label = "Today";
      } else if (dateOnly == DateTime(now.year, now.month, now.day - 1)) {
        label = "Yesterday";
      } else {
        label = "${dateOnly.day}-${dateOnly.month}-${dateOnly.year}";
      }

      if (!grouped.containsKey(label)) {
        grouped[label] = [];
      }
      grouped[label]!.add(txn);
    }

    return grouped;
  }

  // ✅ Export + Share CSV
  Future<void> exportAndShareCSV(BuildContext context) async {
    List<List<dynamic>> rows = [];

    // Headers
    rows.add(["Title", "Amount", "Type", "Date"]);

    // Transactions
    for (var txn in transactionBox.values) {
      rows.add([txn.title, txn.amount, txn.type, txn.date.toIso8601String()]);
    }

    // Convert to CSV string
    String csv = const ListToCsvConverter().convert(rows);

    // Save to file
    final dir = await getApplicationDocumentsDirectory();
    final path = "${dir.path}/transactions.csv";
    final file = File(path);
    await file.writeAsString(csv);

    // ✅ Share file
    await Share.shareXFiles([
      XFile(path),
    ], text: "Here is my Finance Tracker data.");

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("✅ CSV exported & ready to share")),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Finance Tracker"),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: "Export & Share CSV",
            onPressed: () => exportAndShareCSV(context),
          ),
        ],
      ),
      body: ValueListenableBuilder(
        valueListenable: transactionBox.listenable(),
        builder: (context, Box<TransactionModel> box, _) {
          if (box.isEmpty) {
            return const Center(child: Text("No transactions yet"));
          }

          final income = getTotalIncome();
          final expense = getTotalExpense();
          final balance = getBalance();
          final dailyExpenses = getLast7DaysExpenses();

          // Weekly summary
          final totalThisWeek = dailyExpenses.fold(
            0.0,
            (sum, val) => sum + val,
          );
          final avgDaily = totalThisWeek / 7;

          // Grouped transactions
          final transactions = box.values.toList();
          transactions.sort((a, b) => b.date.compareTo(a.date));
          final groupedTxns = groupTransactionsByDate(transactions);

          return SingleChildScrollView(
            child: Column(
              children: [
                // ✅ Balance summary
                Card(
                  margin: const EdgeInsets.all(16),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Balance: GHC ${balance.toStringAsFixed(2)}",
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "Income: GHC ${income.toStringAsFixed(2)}",
                              style: const TextStyle(color: Colors.green),
                            ),
                            Text(
                              "Expense: GHC ${expense.toStringAsFixed(2)}",
                              style: const TextStyle(color: Colors.red),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // ✅ Weekly Summary (overflow fixed)
                Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  color: Colors.blue.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            "This Week: GHC ${totalThisWeek.toStringAsFixed(2)}",
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            "Avg/Day: GHC ${avgDaily.toStringAsFixed(2)}",
                            style: const TextStyle(
                              fontSize: 14,
                              color: Colors.black54,
                            ),
                            textAlign: TextAlign.end,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // ✅ Pie chart
                SizedBox(
                  height: 200,
                  child: PieChart(
                    PieChartData(
                      sections: [
                        PieChartSectionData(
                          value: income,
                          color: Colors.green,
                          title: "Income",
                          titleStyle: const TextStyle(
                            fontSize: 14,
                            color: Colors.white,
                          ),
                        ),
                        PieChartSectionData(
                          value: expense,
                          color: Colors.red,
                          title: "Expense",
                          titleStyle: const TextStyle(
                            fontSize: 14,
                            color: Colors.white,
                          ),
                        ),
                      ],
                      sectionsSpace: 2,
                      centerSpaceRadius: 40,
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // ✅ Bar chart
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    height: 200,
                    child: BarChart(
                      BarChartData(
                        alignment: BarChartAlignment.spaceAround,
                        maxY:
                            (dailyExpenses.reduce((a, b) => a > b ? a : b)) +
                            50,
                        barTouchData: BarTouchData(enabled: true),
                        titlesData: FlTitlesData(
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (value, meta) {
                                final days = [
                                  "M",
                                  "T",
                                  "W",
                                  "T",
                                  "F",
                                  "S",
                                  "S",
                                ];
                                if (value.toInt() >= 0 &&
                                    value.toInt() < days.length) {
                                  return Text(days[value.toInt()]);
                                }
                                return const Text("");
                              },
                            ),
                          ),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(showTitles: true),
                          ),
                          topTitles: AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                        ),
                        borderData: FlBorderData(show: false),
                        barGroups: List.generate(7, (i) {
                          return BarChartGroupData(
                            x: i,
                            barRods: [
                              BarChartRodData(
                                toY: dailyExpenses[i],
                                color: Colors.blue,
                                width: 16,
                              ),
                            ],
                          );
                        }),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // ✅ Grouped transaction list
                ListView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  children: groupedTxns.entries.map((entry) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Date header
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Text(
                            entry.key,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),

                        // Transactions
                        ...entry.value.map((txn) {
                          return ListTile(
                            leading: Icon(
                              txn.type == "income"
                                  ? Icons.arrow_downward
                                  : Icons.arrow_upward,
                              color: txn.type == "income"
                                  ? Colors.green
                                  : Colors.red,
                            ),
                            title: Text(txn.title),
                            trailing: Text(
                              "GHC ${txn.amount.toStringAsFixed(2)}",
                              style: TextStyle(
                                color: txn.type == "income"
                                    ? Colors.green
                                    : Colors.red,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          );
                        }).toList(),
                      ],
                    );
                  }).toList(),
                ),
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        child: const Icon(Icons.add),
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AddTransactionScreen()),
          );
          if (result == true) {
            (context as Element).markNeedsBuild();
          }
        },
      ),
    );
  }
}

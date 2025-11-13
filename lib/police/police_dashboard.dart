import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:flutter_animation_progress_bar/flutter_animation_progress_bar.dart';

class PoliceDashboard extends StatefulWidget {
  @override
  State<PoliceDashboard> createState() => _PoliceDashboardState();
}

class _PoliceDashboardState extends State<PoliceDashboard> {
  int _currentIndex = 0;
  late Stream<QuerySnapshot> _emergenciesStream;

  @override
  void initState() {
    super.initState();
    _emergenciesStream = FirebaseFirestore.instance
        .collection('emergencies')
        .orderBy('timestamp', descending: true)
        .snapshots();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFF0A0E21),
      appBar: AppBar(
        title: Text('SAFESHIELD COMMAND CENTER'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(icon: Icon(Icons.notifications), onPressed: () {}),
          IconButton(icon: Icon(Icons.refresh), onPressed: () {}),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0A0E21), Color(0xFF1D1E33)],
          ),
        ),
        child: Column(
          children: [
            // Stats Overview
            _buildStatsOverview(),
            Expanded(
              child: IndexedStack(
                index: _currentIndex,
                children: [
                  LiveMapView(emergenciesStream: _emergenciesStream),
                  IncidentsList(emergenciesStream: _emergenciesStream),
                  AnalyticsDashboard(emergenciesStream: _emergenciesStream),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  Widget _buildStatsOverview() {
    return StreamBuilder<QuerySnapshot>(
      stream: _emergenciesStream,
      builder: (context, snapshot) {
        int activeEmergencies = 0;
        int totalEmergencies = 0;
        int respondedEmergencies = 0;

        if (snapshot.hasData) {
          totalEmergencies = snapshot.data!.docs.length;
          activeEmergencies = snapshot.data!.docs
              .where((doc) => doc['status'] == 'active')
              .length;
          respondedEmergencies = snapshot.data!.docs
              .where((doc) => doc['status'] == 'responded')
              .length;
        }

        return Container(
          padding: EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _StatCard(
                title: "ACTIVE",
                value: activeEmergencies.toString(),
                color: Colors.redAccent,
                icon: Icons.warning_amber,
              ),
              _StatCard(
                title: "RESPONDED",
                value: respondedEmergencies.toString(),
                color: Colors.greenAccent,
                icon: Icons.check_circle,
              ),
              _StatCard(
                title: "TOTAL",
                value: totalEmergencies.toString(),
                color: Colors.blueAccent,
                icon: Icons.assignment,
              ),
            ],
          ),
        );
      },
    );
  }

  BottomNavigationBar _buildBottomNav() {
    return BottomNavigationBar(
      currentIndex: _currentIndex,
      onTap: (index) => setState(() => _currentIndex = index),
      backgroundColor: Color(0xFF1D1E33),
      selectedItemColor: Colors.blueAccent,
      unselectedItemColor: Colors.white54,
      items: [
        BottomNavigationBarItem(icon: Icon(Icons.map), label: 'Live Map'),
        BottomNavigationBarItem(icon: Icon(Icons.list_alt), label: 'Incidents'),
        BottomNavigationBarItem(
          icon: Icon(Icons.analytics),
          label: 'Analytics',
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final Color color;
  final IconData icon;

  const _StatCard({
    required this.title,
    required this.value,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Container(
        width: 100,
        padding: EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [color.withOpacity(0.2), color.withOpacity(0.1)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 24),
            SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            Text(title, style: TextStyle(fontSize: 12, color: Colors.white70)),
          ],
        ),
      ),
    );
  }
}

class LiveMapView extends StatefulWidget {
  final Stream<QuerySnapshot> emergenciesStream;

  const LiveMapView({required this.emergenciesStream});

  @override
  State<LiveMapView> createState() => _LiveMapViewState();
}

class _LiveMapViewState extends State<LiveMapView> {
  GoogleMapController? _mapController;
  Set<Marker> _markers = {};

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: widget.emergenciesStream,
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          _updateMarkers(snapshot.data!.docs);
        }

        return Card(
          margin: EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: GoogleMap(
              onMapCreated: (controller) => _mapController = controller,
              initialCameraPosition: CameraPosition(
                target: LatLng(-29.3100, 27.4800), // Lesotho coordinates
                zoom: 12,
              ),
              markers: _markers,
              myLocationEnabled: true,
              compassEnabled: true,
            ),
          ),
        );
      },
    );
  }

  void _updateMarkers(List<QueryDocumentSnapshot> docs) {
    _markers.clear();

    for (var doc in docs) {
      final data = doc.data() as Map<String, dynamic>;
      if (data['latitude'] != null && data['longitude'] != null) {
        final marker = Marker(
          markerId: MarkerId(doc.id),
          position: LatLng(data['latitude'], data['longitude']),
          infoWindow: InfoWindow(
            title: data['userName'] ?? 'Unknown User',
            snippet: 'Status: ${data['status']}',
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            data['status'] == 'active'
                ? BitmapDescriptor.hueRed
                : BitmapDescriptor.hueGreen,
          ),
        );
        _markers.add(marker);
      }
    }
    setState(() {});
  }
}

class IncidentsList extends StatelessWidget {
  final Stream<QuerySnapshot> emergenciesStream;

  const IncidentsList({required this.emergenciesStream});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: emergenciesStream,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Center(child: CircularProgressIndicator());
        }

        final emergencies = snapshot.data!.docs;

        return ListView.builder(
          padding: EdgeInsets.all(16),
          itemCount: emergencies.length,
          itemBuilder: (context, index) {
            final doc = emergencies[index];
            final data = doc.data() as Map<String, dynamic>;

            return _IncidentCard(
              data: data,
              docId: doc.id,
              onRespond: () => _updateEmergencyStatus(doc.id),
            );
          },
        );
      },
    );
  }

  void _updateEmergencyStatus(String docId) {
    FirebaseFirestore.instance.collection('emergencies').doc(docId).update({
      'status': 'responded',
      'responseTime': FieldValue.serverTimestamp(),
      'respondingOfficer': 'Officer ${DateTime.now().millisecond}',
    });
  }
}

class _IncidentCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final String docId;
  final VoidCallback onRespond;

  const _IncidentCard({
    required this.data,
    required this.docId,
    required this.onRespond,
  });

  @override
  Widget build(BuildContext context) {
    bool isActive = data['status'] == 'active';
    Timestamp? timestamp = data['timestamp'];

    return Card(
      margin: EdgeInsets.only(bottom: 12),
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              isActive
                  ? Colors.redAccent.withOpacity(0.1)
                  : Colors.greenAccent.withOpacity(0.1),
              Colors.transparent,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(15),
        ),
        child: ListTile(
          leading: Icon(
            isActive ? Icons.warning_amber : Icons.check_circle,
            color: isActive ? Colors.redAccent : Colors.greenAccent,
            size: 30,
          ),
          title: Text(
            data['userName'] ?? 'Unknown User',
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Location: ${data['latitude']?.toStringAsFixed(4)}, ${data['longitude']?.toStringAsFixed(4)}',
              ),
              if (timestamp != null)
                Text(
                  'Time: ${DateFormat('MMM dd, HH:mm:ss').format(timestamp.toDate())}',
                ),
              if (data['respondingOfficer'] != null)
                Text('Officer: ${data['respondingOfficer']}'),
            ],
          ),
          trailing: isActive
              ? ElevatedButton(
                  onPressed: onRespond,
                  child: Text('RESPOND'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                  ),
                )
              : Icon(Icons.verified, color: Colors.green),
        ),
      ),
    );
  }
}

class AnalyticsDashboard extends StatelessWidget {
  final Stream<QuerySnapshot> emergenciesStream;

  const AnalyticsDashboard({required this.emergenciesStream});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: emergenciesStream,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Center(child: CircularProgressIndicator());
        }

        // Analytics calculations
        final emergencies = snapshot.data!.docs;
        final today = DateTime.now();
        final todayEmergencies = emergencies.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final timestamp = data['timestamp'] as Timestamp?;
          if (timestamp == null) return false;
          final date = timestamp.toDate();
          return date.year == today.year &&
              date.month == today.month &&
              date.day == today.day;
        }).length;

        final responseTimes = emergencies
            .where((doc) => doc['responseTime'] != null)
            .map((doc) {
              final data = doc.data() as Map<String, dynamic>;
              final triggerTime = (data['timestamp'] as Timestamp).toDate();
              final responseTime = (data['responseTime'] as Timestamp).toDate();
              return responseTime.difference(triggerTime).inMinutes;
            })
            .toList();

        final avgResponseTime = responseTimes.isNotEmpty
            ? responseTimes.reduce((a, b) => a + b) ~/ responseTimes.length
            : 0;

        return Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            children: [
              // Response Time Card
              Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text(
                        'Average Response Time',
                        style: TextStyle(fontSize: 18),
                      ),
                      SizedBox(height: 10),
                      Text(
                        '$avgResponseTime min',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 10),
                      FAProgressBar(
                        currentValue: avgResponseTime.clamp(0, 30).toDouble(),
                        maxValue: 30,
                        size: 20,
                        animatedDuration: Duration(milliseconds: 1000),
                        direction: Axis.horizontal,
                        borderRadius: BorderRadius.circular(10),
                        backgroundColor: Color(0xFF1D1E33),
                        progressColor: avgResponseTime <= 10
                            ? Colors.green
                            : avgResponseTime <= 20
                            ? Colors.orange
                            : Colors.red,
                      ),
                    ],
                  ),
                ),
              ),

              SizedBox(height: 16),

              // Today's Activity
              Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Column(
                        children: [
                          Text('Today', style: TextStyle(fontSize: 16)),
                          Text(
                            '$todayEmergencies',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      Column(
                        children: [
                          Text('This Week', style: TextStyle(fontSize: 16)),
                          Text(
                            '${emergencies.length}',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

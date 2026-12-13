//================================================================//
// NAMA FILE: VIDEO_PROJECT.DART                                  //
// PATH/DIREKTORI: LIB/MODELS/VIDEO_PROJECT.DART                  //
// FUNGSI UTAMA: MODEL DATA PROYEK VIDEO DENGAN DUKUNGAN TIER     //
//================================================================//

//No ke-1.........................................................//
// IMPORT DEPENDENSI & SETUP MODEL                                //
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:collection/collection.dart'; 
//Akhir Blok 1....................................................//

//No ke-2.........................................................//
// SETUP KELAS VIDEO_PROJECT UTAMA                                //
class VideoProject {
  final String id;
  final String userId;
  final String title;
  final String description; 
  final String rawScript;
  final String imageStyle;
  final String aspectRatio;
  final String language;
  final String voice;
  final List<Map<String, dynamic>> identifiedCharacters;
  final String? status;
  final Timestamp createdAt;
  final Timestamp updatedAt;
  final String? thumbnailImageUrl;
  final String? errorDetail;
  final String? thumbnailPrompt;
  final String? finalVideoUrl;
  final Map<String, dynamic>? visualSettings; 
  final Timestamp? renderStartedAt;

  // [BARU]: Menyimpan Level Biaya (Good, Standard, Low) & Jumlah Kalimat Per Segmen
  final String costLevel;
  final dynamic sentencesPerSegment;

  VideoProject({
    required this.id,
    required this.userId,
    required this.title,
    required this.description, 
    required this.rawScript,
    required this.imageStyle,
    required this.aspectRatio,
    required this.language,
    required this.voice,
    required this.identifiedCharacters,
    this.status,
    required this.createdAt,
    required this.updatedAt,
    this.thumbnailImageUrl,
    this.errorDetail,
    this.thumbnailPrompt,
    this.finalVideoUrl,
    this.visualSettings, 
    this.renderStartedAt, 
    this.costLevel = 'Standard', // Default Standard
    this.sentencesPerSegment = 1,
  });
//Akhir Blok 2....................................................//

//No ke-3.........................................................//
// FACTORY CONSTRUCTOR FROM FIRESTORE                             //
  factory VideoProject.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;

    Timestamp _getTimestamp(dynamic value) {
        if (value is Timestamp) return value;
        if (value is Map && value.containsKey('_seconds')) {
            try { return Timestamp(value['_seconds'], value['_nanoseconds'] ?? 0); } catch (_) {}
        }
        return Timestamp.now(); 
    }
    
    Timestamp? _getNullableTimestamp(dynamic value) {
      if (value == null) return null;
      if (value is Timestamp) return value;
      if (value is Map && value.containsKey('_seconds')) {
            try { return Timestamp(value['_seconds'], value['_nanoseconds'] ?? 0); } catch (_) {}
      }
      return null; 
    }

    return VideoProject(
      id: doc.id,
      userId: data['userId'] as String? ?? '',
      title: data['title'] as String? ?? 'Untitled Project',
      description: data['description'] as String? ?? "Created @ majiku.net\nAuto Video Content & Film Maker",
      rawScript: data['rawScript'] as String? ?? '',
      imageStyle: data['imageStyle'] as String? ?? 'Realistic',
      aspectRatio: data['aspectRatio'] as String? ?? '16:9',
      language: data['language'] as String? ?? 'Indonesian',
      voice: data['voice'] as String? ?? 'id-ID-Chirp3-HD-Achernar',
      identifiedCharacters: (data['identifiedCharacters'] is List)
          ? List<Map<String, dynamic>>.from(
              (data['identifiedCharacters'] as List).map((item) =>
                  item is Map ? Map<String, dynamic>.from(item) : {}))
          : [], 
      status: data['status'] as String?,
      createdAt: _getTimestamp(data['createdAt']), 
      updatedAt: _getTimestamp(data['updatedAt']), 
      thumbnailImageUrl: data['thumbnailImageUrl'] as String?,
      errorDetail: data['errorDetail'] as String?,
      thumbnailPrompt: data['thumbnailPrompt'] as String?,
      finalVideoUrl: data['finalVideoUrl'] as String?,
      visualSettings: data['visualSettings'] is Map
              ? Map<String, dynamic>.from(data['visualSettings'])
              : null, 
      renderStartedAt: _getNullableTimestamp(data['renderStartedAt']),
      // [BARU]: Parsing aman costLevel dan sentencesPerSegment
      costLevel: data['costLevel'] as String? ?? 'Standard',
      sentencesPerSegment: data['sentencesPerSegment'] ?? 1,
    );
  }
//Akhir Blok 3....................................................//

//No ke-4.........................................................//
// METHOD TOFIRESTORE                                             //
  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'title': title,
      'description': description, 
      'rawScript': rawScript,
      'imageStyle': imageStyle,
      'aspectRatio': aspectRatio,
      'language': language,
      'voice': voice,
      'identifiedCharacters': identifiedCharacters,
      if (status != null) 'status': status,
      'updatedAt': FieldValue.serverTimestamp(), 
      if (thumbnailImageUrl != null) 'thumbnailImageUrl': thumbnailImageUrl,
      if (errorDetail != null) 'errorDetail': errorDetail,
      if (thumbnailPrompt != null) 'thumbnailPrompt': thumbnailPrompt,
      if (finalVideoUrl != null) 'finalVideoUrl': finalVideoUrl,
      if (visualSettings != null) 'visualSettings': visualSettings,
      if (renderStartedAt != null) 'renderStartedAt': renderStartedAt,
      // [BARU]: Disimpan ke Firestore
      'costLevel': costLevel,
      'sentencesPerSegment': sentencesPerSegment,
    };
  }
//Akhir Blok 4....................................................//

//No ke-5.........................................................//
// COPYWITH METHOD                                                //
  VideoProject copyWith({
    String? id, String? userId, String? title, String? description, 
    String? rawScript, String? imageStyle, String? aspectRatio, String? language, String? voice,
    List<Map<String, dynamic>>? identifiedCharacters, String? status,
    Timestamp? createdAt, Timestamp? updatedAt, String? thumbnailImageUrl,
    String? errorDetail, String? thumbnailPrompt, String? finalVideoUrl,
    Map<String, dynamic>? visualSettings, 
    bool clearVisualSettings = false, 
    Timestamp? renderStartedAt,
    bool clearRenderStartedAt = false, 
    String? costLevel,
    dynamic sentencesPerSegment,
  }) {
    return VideoProject(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      description: description ?? this.description, 
      rawScript: rawScript ?? this.rawScript,
      imageStyle: imageStyle ?? this.imageStyle,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      language: language ?? this.language,
      voice: voice ?? this.voice,
      identifiedCharacters: identifiedCharacters ?? this.identifiedCharacters,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      thumbnailImageUrl: thumbnailImageUrl ?? this.thumbnailImageUrl,
      errorDetail: errorDetail ?? this.errorDetail,
      thumbnailPrompt: thumbnailPrompt ?? this.thumbnailPrompt,
      finalVideoUrl: finalVideoUrl ?? this.finalVideoUrl,
      visualSettings: clearVisualSettings ? null : (visualSettings ?? this.visualSettings),
      renderStartedAt: clearRenderStartedAt ? null : (renderStartedAt ?? this.renderStartedAt),
      costLevel: costLevel ?? this.costLevel,
      sentencesPerSegment: sentencesPerSegment ?? this.sentencesPerSegment,
    );
  }
//Akhir Blok 5....................................................//

//No ke-6.........................................................//
// OPERATORS OVERRIDE & HASHCODE                                  //
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final listEquals = const DeepCollectionEquality().equals;
    final mapEquals = const DeepCollectionEquality().equals;

    return other is VideoProject &&
        other.id == id &&
        other.userId == userId &&
        other.title == title &&
        other.description == description && 
        other.rawScript == rawScript &&
        other.imageStyle == imageStyle &&
        other.aspectRatio == aspectRatio &&
        other.language == language &&
        other.voice == voice &&
        listEquals(other.identifiedCharacters, identifiedCharacters) && 
        other.status == status &&
        other.createdAt == createdAt && 
        other.updatedAt == updatedAt && 
        other.thumbnailImageUrl == thumbnailImageUrl &&
        other.errorDetail == errorDetail &&
        other.thumbnailPrompt == thumbnailPrompt &&
        other.finalVideoUrl == finalVideoUrl &&
        mapEquals(other.visualSettings, visualSettings) && 
        other.renderStartedAt == renderStartedAt &&
        other.costLevel == costLevel &&
        other.sentencesPerSegment == sentencesPerSegment;
  }

  @override
  int get hashCode {
    final listHash = const DeepCollectionEquality().hash;
    final mapHash = const DeepCollectionEquality().hash;

    return id.hashCode ^ userId.hashCode ^ title.hashCode ^ description.hashCode ^ 
        rawScript.hashCode ^ imageStyle.hashCode ^ aspectRatio.hashCode ^ language.hashCode ^ voice.hashCode ^
        listHash(identifiedCharacters).hashCode ^
        status.hashCode ^ createdAt.hashCode ^ updatedAt.hashCode ^
        thumbnailImageUrl.hashCode ^ errorDetail.hashCode ^ thumbnailPrompt.hashCode ^
        finalVideoUrl.hashCode ^
        mapHash(visualSettings).hashCode ^ 
        renderStartedAt.hashCode ^
        costLevel.hashCode ^
        sentencesPerSegment.hashCode;
  }
}
//Akhir Blok 6....................................................//
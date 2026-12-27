/// A chat message to send, with optional media.
class MessageDraft {
  const MessageDraft(this.content, {this.mediaUrl, this.mediaType});

  final String content;
  final String? mediaUrl;
  final String? mediaType;

  Map<String, dynamic> toJson() => {
        'content': content,
        if (mediaUrl != null) 'mediaUrl': mediaUrl,
        if (mediaType != null) 'mediaType': mediaType,
      };
}

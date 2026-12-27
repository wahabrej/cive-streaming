import 'package:flutter/material.dart';

import '../data/room_repository.dart';

class CreateRoomRequest {
  const CreateRoomRequest({required this.type, required this.title});

  final RoomType type;
  final String title;
}

class CreateRoomDialog extends StatefulWidget {
  const CreateRoomDialog({this.initialType = RoomType.live, super.key});

  final RoomType initialType;

  @override
  State<CreateRoomDialog> createState() => _CreateRoomDialogState();
}

class _CreateRoomDialogState extends State<CreateRoomDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  late RoomType _type = widget.initialType;

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      CreateRoomRequest(type: _type, title: _titleController.text.trim()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Create a room'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<RoomType>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Room type'),
              items: RoomType.values
                  .map(
                    (type) =>
                        DropdownMenuItem(value: type, child: Text(type.label)),
                  )
                  .toList(),
              onChanged: (type) {
                if (type != null) setState(() => _type = type);
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('roomTitleField'),
              controller: _titleController,
              autofocus: true,
              maxLength: 120,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                labelText: 'Room name',
                hintText: 'e.g. Evening hangout',
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Enter a room name';
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Create')),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:pantry/blocs/auth_cubit.dart';
import 'package:pantry/ui/widgets/login_form.dart';

class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(

      appBar: AppBar(title: const Text('Connexion')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: BlocConsumer<AuthCubit, AuthState>(
          listener: (context, state) {
            if (state is SignedIn) {
              context.go('/');
            }
          },
          builder: (context, state) => LoginForm(

            busy: state is SigningIn,
            errorText: state is SignedOut && state.failure != null
                ? 'Connexion refusée.'
                : null,
            onSubmit: context.read<AuthCubit>().signIn,
            
          ),
        ),
      ),
    );
  }
}
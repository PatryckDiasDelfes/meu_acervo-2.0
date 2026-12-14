import { ApiProperty } from '@nestjs/swagger';
import { RegistrationInput } from './registration-input.dto.js';

export class Registration extends RegistrationInput {
  @ApiProperty({type: [String]}) declare copyIds: string[];
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty({ format: 'uuid' }) declare acervoId: string;
}

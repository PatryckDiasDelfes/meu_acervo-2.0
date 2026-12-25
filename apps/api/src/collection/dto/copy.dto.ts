import { ApiProperty } from '@nestjs/swagger';
import { Edition } from '../../catalog/dto/edition.dto.js';

export class Copy {
  @ApiProperty() declare archived: boolean;
  @ApiProperty() declare copyVersion: number;
  @ApiProperty() declare tag: string;
  @ApiProperty() declare position: string;
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty({ format: 'uuid' }) declare registrationId: string;
  @ApiProperty() declare ordinal: number;
  @ApiProperty() declare quantity: number;
  @ApiProperty({ type: String, nullable: true }) declare shelf: string | null;
  @ApiProperty({type:String,nullable:true}) declare shelfId: string | null;
  @ApiProperty() declare loaned: boolean;
  @ApiProperty() declare series: string;
  @ApiProperty() declare volume: number;
  @ApiProperty() declare total: number;
  @ApiProperty() declare series: string;
  @ApiProperty() declare volume: number;
  @ApiProperty() declare total: number;
  @ApiProperty({ type: Edition }) declare edition: Edition;
}

import { ApiProperty } from '@nestjs/swagger';
import { categories, type Category } from '../catalog.constants.js';

export class Edition {
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty({ format: 'uuid' }) declare workId: string;
  @ApiProperty({type:String,nullable:true,required:false}) declare author?: string|null;
  @ApiProperty({type:Boolean,required:false}) declare externalCover?: boolean;
  @ApiProperty() declare title: string;
  @ApiProperty({ enum: categories }) declare category: Category;
  @ApiProperty() declare label: string;
  @ApiProperty() declare isPrivate: boolean;
  @ApiProperty({ type: String, nullable: true }) declare publisher: string | null;
  @ApiProperty({ type: String, nullable: true }) declare isbn: string | null;
}
